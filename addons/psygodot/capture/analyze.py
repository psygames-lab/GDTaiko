"""Align decoded presentation timestamps with PsyGodot synchronization events."""
import html
import json
import platform
from pathlib import Path

import av
import numpy as np


def pulse_visible(frame):
    rgb = frame.to_ndarray(width=320, height=180, format="rgb24")
    red, green, blue = rgb.transpose(2, 0, 1)
    magenta = (red > 165) & (blue > 155) & (green < 95)
    lime = (green > 155) & (red < 105) & (blue < 105)
    # Match adjacent magenta / green / magenta bars on multiple scan lines.
    for step in (3, 5, 7, 9, 12, 16):
        matches = magenta[:, :-2*step] & lime[:, step:-step] & magenta[:, 2*step:]
        if np.any(matches.sum(axis=1) >= 2) and np.count_nonzero(matches.any(axis=1)) >= 3:
            return True
    return False


def find_pulses(container, lo, hi):
    origin = (container.start_time or 0) / av.time_base
    container.seek(int((origin + max(0, lo)) * av.time_base))
    previous = False
    pulses = []
    for frame in container.decode(video=0):
        t = float(frame.time) - origin
        if t < lo - 0.05:
            continue
        if t > hi:
            break
        visible = pulse_visible(frame)
        if visible and not previous:
            pulses.append(t)
        previous = visible
    return pulses


def audio_onset(container, near):
    if not container.streams.audio:
        return None
    origin = (container.start_time or 0) / av.time_base
    lo, hi = max(0, near - 0.45), near + 0.45
    container.seek(int((lo + origin) * av.time_base))
    for frame in container.decode(audio=0):
        t = float(frame.time) - origin
        if t > hi:
            break
        if t < lo - 0.05:
            continue
        wave = frame.to_ndarray()[0].astype(float)
        if frame.format.name.startswith("s16"):
            wave /= 32768
        n = frame.sample_rate // 100
        carrier = np.exp(-2j * np.pi * 1000 * np.arange(n) / frame.sample_rate)
        for i in range(0, len(wave) - n + 1, n):
            sample = wave[i:i+n]
            amp = abs(sample @ carrier) * 2 / n
            if amp > 0.012 and amp > np.sqrt(np.mean(sample**2)):
                return t + i / frame.sample_rate
    return None


def finalize(folder, sid, video, report):
    events = []
    with (folder / (sid + "_raw_events.jsonl")).open(encoding="utf-8") as f:
        for line in f:
            row = json.loads(line)
            if row["event_type"] != "frame":
                events.append(row)
    markers = [r for r in events if r["event_tag"] == "sync_pulse"]
    if len(markers) < 2 or [markers[0]["payload"]["label"], markers[-1]["payload"]["label"]] != ["start", "end"]:
        raise ValueError("Missing start/end sync events; video retained")
    with av.open(str(video)) as media:
        report["video_fps"] = float(media.streams.video[0].average_rate)
        duration = media.duration / av.time_base
        starts = find_pulses(media, 0, min(6, duration))
        ends = find_pulses(media, max(0, duration - 5), duration)
        if not starts or not ends or ends[-1] <= starts[0]:
            raise ValueError("Could not identify both visual markers in the captured game")
        a, b = starts[0], ends[-1]
        start, end = [r["session_elapsed_usec"] / 1e6 for r in (markers[0], markers[-1])]
        scale = (b-a)/(end-start)
        offset = a - scale*start
        if abs(scale-1) > 0.02:
            raise ValueError("Sync markers inconsistent with session duration")
        report.update(scale=scale, offset_seconds=offset, anchors=[], checks=[])
        for row, t in zip((markers[0], markers[-1]), (a, b)):
            report["anchors"].append({"event_id":row["event_id"], "video_seconds":t,
                                      "session_us":row["session_elapsed_usec"], "audio_seconds":audio_onset(media,t)})
        report["audio_sync"] = "verified" if all(item["audio_seconds"] is not None for item in report["anchors"]) else "missing_tone"
        if report["audio_sync"] == "verified":
            first, last = [p["audio_seconds"] for p in report["anchors"]]
            audio_scale = (last - first) / (end - start)
            report["audio_mapping"] = {"scale":audio_scale, "offset_seconds":first - audio_scale * start}
        for row in markers[1:-1]:
            predicted = offset + scale * row["session_elapsed_usec"] / 1e6
            candidates = find_pulses(media, predicted - 0.35, predicted + 0.35)
            if candidates:
                observed = min(candidates, key=lambda t:abs(t-predicted))
                check = {"event_id":row["event_id"], "predicted":predicted,
                         "observed":observed, "error_ms":1000*(observed-predicted)}
                if "audio_mapping" in report:
                    observed_audio = audio_onset(media, observed)
                    if observed_audio is not None:
                        predicted_audio = first + audio_scale * (row["session_elapsed_usec"]/1e6 - start)
                        check.update(audio_observed=observed_audio, audio_error_ms=1000*(observed_audio-predicted_audio))
                report["checks"].append(check)
    template = Path(__file__).with_name("bench.html").read_text("utf-8")
    buttons = []
    for row in events:
        sec = row["session_elapsed_usec"]/1e6
        block = row.get("block_index")
        label = ("Block %d · " % block if block else "") + row["event_tag"]
        buttons.append('<button id="{}" data-time="{:.7f}">{:.3f} s · {}</button>'.format(
            html.escape(row["event_id"], quote=True), max(0, offset+scale*sec), sec, html.escape(label)))
    page = template.replace("{{video}}", html.escape(video.name, quote=True)).replace("{{events}}", "\n".join(buttons))
    page = page.replace("{{audio_status}}", "" if report["audio_sync"] == "verified" else "音频同步提示音不完整")
    (folder / "bench.html").write_text(page, encoding="utf-8")
    report["status"] = "aligned"
    session = json.loads((folder / (sid + "_session_manifest.json")).read_text("utf-8"))
    if session["metadata"].get("purpose") == "timing_calibration":
        checks = report["checks"]
        expected = session["metadata"]["validation_pulses"]
        complete = (len(checks) == expected and all("audio_error_ms" in c for c in checks)
                    and session["recording"]["complete"])
        profile = {"kind":"psygodot_calibration", "status":"complete" if complete else "incomplete",
                   "session_id":sid, "host":platform.node(), "obs_profile":report["obs_profile"],
                   "obs_scene":report["obs_scene"], "fps":report["video_fps"], "checks":checks,
                   "expected_checks":expected, "time_reference":"game_session_clock"}
        if checks:
            for key in ("error_ms", "audio_error_ms"):
                values = [abs(c[key]) for c in checks if key in c]
                if values:
                    profile[key + "_max_abs"] = max(values)
        (folder / "calibration.json").write_text(json.dumps(profile, indent=2), encoding="utf-8")
