"""Measure isolated Perfect hit popups and drum sounds against serial receipts."""
import argparse
import json
from pathlib import Path

import av
import numpy as np
from playwright.sync_api import sync_playwright
from scipy.io import wavfile
from scipy.signal import correlate, resample_poly


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def decode_video(path):
    # The experiment captures a centered 16:9 game fitted inside the OBS canvas.
    # Count gold lettering in the judgment label only, above the note lane.
    times, counts = [], []
    with av.open(str(path)) as container:
        origin = (container.start_time or 0) / av.time_base
        for frame in container.decode(video=0):
            width, height = frame.width, frame.height
            scale = min(width / 1280, height / 720)
            left, top = (width - 1280 * scale) / 2, (height - 720 * scale) / 2
            x1, x2 = [round(left + x * scale) for x in (162, 358)]
            y1, y2 = [round(top + y * scale) for y in (174, 212)]
            rgb = frame.to_ndarray(format="rgb24")[y1:y2, x1:x2].astype(float)
            r, g, b = rgb.transpose(2, 0, 1)
            gold = (r > 205) & (g > 147) & (g < 227) & (b < 141) & (r-g > 25)
            counts.append(gold.sum() / gold.size)
            times.append(frame.time - origin)
    return np.array(times), np.array(counts)


def visible_frame(times, counts, prediction):
    # The popup is hidden before each isolated trial strike. Require a sustained
    # increase in independently observed gold glyph area over that local baseline.
    baseline = counts[(times > prediction-.35) & (times < prediction-.20)]
    indices = np.flatnonzero((times >= prediction-.20) & (times <= prediction+.25))
    threshold = max(baseline) + .02
    for index in indices:
        if min(counts[index:index+2]) > threshold:
            return float(times[index]), float(counts[index]), float(threshold)
    raise ValueError(f"Perfect popup was not identifiable near {prediction:.3f}s")


def decode_audio(path):
    with av.open(str(path)) as container:
        origin = (container.start_time or 0) / av.time_base
        frames = list(container.decode(audio=0))
        rate = frames[0].sample_rate
        if any(abs(b.time-a.time-a.samples/rate) > 1.5/rate for a,b in zip(frames,frames[1:])):
            raise ValueError("Audio track has a timestamp discontinuity")
        return np.concatenate([f.to_ndarray()[0] for f in frames]), rate, frames[0].time-origin


def audible_sample(audio, rate, start, template_file, prediction):
    src_rate, template = wavfile.read(template_file)
    template = template.astype(float)
    if template.ndim == 2:
        template = template[:, 0]
    template = resample_poly(template, rate, src_rate)
    first = round((prediction-.25-start)*rate)
    data = audio[first:first + round(.50*rate) + len(template)].astype(float)
    dots = correlate(data, template, mode="valid", method="fft")
    energy = np.cumsum(np.r_[0, data*data])
    norms = np.sqrt(np.maximum(energy[len(template):]-energy[:-len(template)], 0))
    coeff = dots / np.maximum(norms*np.linalg.norm(template), 1.e-12)
    index = int(np.argmax(coeff))
    if coeff[index] < .30 or index in (0, len(coeff)-1):
        raise ValueError(f"{template_file.name} unresolved at {prediction:.3f}s (r={coeff[index]:.3f})")
    return start + (first+index)/rate, float(coeff[index])


def click_events(folder, checks):
    with sync_playwright() as pw:
        browser = pw.chromium.launch(channel="chrome", headless=True)
        page = browser.new_page()
        page.goto((folder/"bench.html").as_uri())
        page.wait_for_function("document.querySelector('video').readyState >= 2")
        page.evaluate("""() => {
            const v = document.querySelector('video');
            function next(_, m) { v.dataset.framePts=m.mediaTime; v.requestVideoFrameCallback(next); }
            v.requestVideoFrameCallback(next);
        }""")
        for check in checks:
            eid = check["event_id"]
            button = page.locator("#"+eid)
            target = float(button.get_attribute("data-time"))
            button.click()
            page.wait_for_function("""([id,t]) => {
                const v=document.querySelector('video');
                return !v.seeking && document.querySelector('output').textContent.includes(id)
                       && Math.abs(v.currentTime-t)<0.001 && Math.abs(Number(v.dataset.framePts)-t)<0.10;
            }""", arg=[eid,target])
            t, pts = page.locator("video").evaluate("v=>[v.currentTime,Number(v.dataset.framePts)]")
            check.update(bench_click_seconds=t, bench_frame_pts_seconds=pts,
                         popup_on_clicked_frame=pts >= check["popup_seconds"]-.00001)
        browser.close()


def verify(folder):
    sid = folder.name
    media = read(folder/"media.json")
    alignment = read(folder/"sample_alignment.json")
    receipt = read(folder/"received_markers.json")
    manifest = read(folder/(sid+"_session_manifest.json"))
    assert manifest["recording"]["complete"] and manifest["metadata"]["calibration_id"]
    assert sid == media["session_id"] == alignment["session_id"] == receipt["session_id"]
    assert receipt["status"] == "complete" and receipt["source"] == "pyserial_loopback_mock"
    rows = [json.loads(line) for line in (folder/(sid+"_raw_events.jsonl")).read_text("utf-8").splitlines()]
    assert [r["payload"]["label"] for r in rows if r["event_tag"]=="sync_pulse"] == ["start","end"]
    hits = {r["payload"]["input_index"]:r for r in rows if r["event_tag"] == "note_hit"}
    strokes = [r for r in rows if r["event_tag"]=="player_response"]
    assert strokes and len(strokes)==len(hits)
    by_id = {m["event_id"]:m for m in receipt["markers"]}
    path = folder/media["video"]
    times, counts = decode_video(path)
    audio, rate, start = decode_audio(path)
    checks = []
    for row in strokes:
        event_id, p = row["event_id"], row["payload"]
        ref = by_id[event_id]
        hit = hits[p["input_index"]]
        assert ref["code"] == 12 and hit["payload"]["judgment"].lower() == "perfect"
        check = {"event_id":event_id,"hit_id":hit["event_id"],"lane":p["lane"],
                 "judgment":hit["payload"]["judgment"],"reference_sample":ref["sample"]}
        for track in ("video","audio"):
            m = alignment["maps"][track]
            prediction = (ref["sample"]-m["sample_at_zero"])/m["samples_per_second"]
            if track == "video":
                point, area, threshold = visible_frame(times,counts,prediction)
                check.update(popup_seconds=point, gold_fraction=area, gold_threshold=threshold)
            else:
                point, quality = audible_sample(audio,rate,start,folder/(p["lane"]+".wav"),prediction)
                check.update(drum_seconds=point,template_correlation=quality)
            check[track+"_error_ms"] = round(1000*(point-prediction)*m["samples_per_second"]/alignment["sample_rate_hz"],2)
        checks.append(check)
    click_events(folder, checks)
    return {"session_id":sid,"reference":receipt["source"],"fps":media["video_fps"],
            "error_sign":"observed minus predicted from received player_response",
            "checks":checks}


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("session",type=Path)
    args = parser.parse_args()
    folder = args.session.resolve()
    report = verify(folder)
    (folder/"hit_validation.json").write_text(json.dumps(report,indent=2),encoding="utf-8")
    print(json.dumps(report,indent=2))
