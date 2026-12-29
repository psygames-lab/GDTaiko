"""Per-session OBS controller. Never writes to the event logger's manifest."""
import ctypes
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time


def save(path, value):
    temp = path.with_suffix(".tmp")
    temp.write_text(json.dumps(value, ensure_ascii=False, indent=2), encoding="utf-8")
    temp.replace(path)


def connect():
    import obsws_python
    portable = Path(os.getenv("LOCALAPPDATA", ".")) / "PsyGodotCapture/obs"
    standard = Path(os.getenv("APPDATA", ".")) / "obs-studio"
    config = Path(os.getenv("PSYGODOT_OBS_CONFIG", standard / "plugin_config/obs-websocket/config.json"))
    portable_config = portable / "config/obs-studio/plugin_config/obs-websocket/config.json"
    if not config.exists() and "PSYGODOT_OBS_CONFIG" not in os.environ:
        config = portable_config
    settings = json.loads(config.read_text("utf-8-sig"))
    def client():
        return obsws_python.ReqClient(host="127.0.0.1", port=settings.get("server_port", 4455),
                                      password=settings.get("server_password", ""), timeout=5)
    try:
        return client()
    except ConnectionRefusedError:
        if config != portable_config:
            raise
    binary = portable / "bin/64bit/obs64.exe"
    subprocess.Popen([str(binary), "--portable", "--minimize-to-tray", "--disable-shutdown-check"],
                     cwd=binary.parent)
    for _ in range(50):
        time.sleep(0.2)
        try:
            return client()
        except ConnectionRefusedError:
            pass
    raise RuntimeError("OBS did not start")


def parent_alive(pid):
    if os.name == "nt":
        kernel = ctypes.windll.kernel32
        handle = kernel.OpenProcess(0x100000, False, pid)
        if not handle:
            return False
        try:
            return kernel.WaitForSingleObject(handle, 0) == 258
        finally:
            kernel.CloseHandle(handle)
    try:
        os.kill(pid, 0)
        return True
    except ProcessLookupError:
        return False


def run(folder, sid, pid, report):
    from analyze import finalize
    client = connect()
    if client.get_record_status().output_active:
        raise RuntimeError("OBS is already recording; this session cannot claim it")
    before = client.get_stats()
    report["obs_profile"] = client.get_profile_list().current_profile_name
    report["obs_scene"] = client.get_current_program_scene().scene_name
    client.start_record()
    try:
        for _ in range(50):
            if client.get_record_status().output_active:
                break
            time.sleep(0.1)
        else:
            raise RuntimeError("OBS did not confirm recording")
        (folder / "capture.ready").touch()
        while not (folder / "capture.stop").exists() and parent_alive(pid):
            time.sleep(0.1)
    finally:
        if not client.get_record_status().output_active:
            raise RuntimeError("OBS output is inactive; check the recording directory and encoder")
        after = client.get_stats()
        source = Path(client.stop_record().output_path)
        report["obs_output"] = str(source)
        report["obs_frames"] = {key: getattr(after, key) - getattr(before, key)
                                for key in ("render_skipped_frames", "render_total_frames")}
        # OBS resets output counters when the recording starts.
        for key in ("output_skipped_frames", "output_total_frames"):
            report["obs_frames"][key] = getattr(after, key)
        # StopRecord can reply before the Windows muxer releases the file.
        # Claim it on its original volume before attempting a cross-volume copy.
        staged = source.with_name(sid + source.suffix)
        if staged.exists():
            raise FileExistsError(staged)
        for attempt in range(100):
            try:
                source.rename(staged)
                break
            except PermissionError:
                if attempt == 99:
                    raise
                time.sleep(0.1)
        report["obs_output"] = str(staged)
        (folder / "capture.stopped").touch()
    dest = folder / ("gameplay" + source.suffix.lower())
    if dest.exists():
        raise FileExistsError(dest)
    shutil.move(str(staged), dest)
    report.pop("obs_output")
    report.update(video=dest.name, status="processing")
    save(folder / "media.json", report)
    # Game-side event stream closes after the recording output stops.
    manifest = folder / (sid + "_session_manifest.json")
    for _ in range(150):
        try:
            if json.loads(manifest.read_text("utf-8"))["recording"]["status"] == "closed":
                break
        except (OSError, KeyError, ValueError):
            pass
        time.sleep(0.1)
    finalize(folder, sid, dest, report)


if __name__ == "__main__":
    directory, session, parent = sys.argv[1:]
    directory = Path(directory)
    result = {"session_id": session, "status": "starting"}
    save(directory / "media.json", result)
    try:
        run(directory, session, int(parent), result)
    except Exception as exc:
        result.update(status="failed", error=str(exc) or type(exc).__name__)
    finally:
        save(directory / "media.json", result)
