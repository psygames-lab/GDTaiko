# GDTaiko

[![GDTaiko — three drummers from Parade, Noir and Rooftop. Watch the launch trailer.](.github/media/cover.webp)](#launch-trailer)

<p align="center">
  <a href="https://github.com/psygames-lab/GDTaiko/releases/download/v0.1.0/GDTaiko-v0.1.0-windows-x86_64.zip"><img src=".github/media/download.svg" alt="Download GDTaiko v0.1.0 for Windows x64 (ZIP)" width="260"></a>
  <a href="#launch-trailer"><img src=".github/media/watch.svg" alt="Watch the launch trailer" width="214"></a>
</p>

<p align="center">
  <strong>Two keys. Three stages. Can you hit every note?</strong><br>
  两个按键，三座舞台。敢冲全连吗？
</p>

## Launch trailer

**57.5 s** · Turn on sound for all three original tracks. 打开声音，跟着鼓点切换舞台。

https://github.com/user-attachments/assets/c2cdfee1-e695-43fa-8ec8-78d0fb3d1a1a

[Download the 1080p60 trailer (MP4, 129 MB)](https://github.com/psygames-lab/GDTaiko/releases/download/v0.1.0/GDTaiko-Launch-Trailer-1080p60.mp4) · [Release notes & checksums](https://github.com/psygames-lab/GDTaiko/releases/tag/v0.1.0)

## Built-in songs

| Block Party Beat · 街区开拍 | Midnight Alibi · 午夜不在场 | Rooftop Rush · 天台疾驰 |
| :---: | :---: | :---: |
| [![A 100-hit combo at the sunset parade](.github/media/parade.webp)](.github/media/parade.webp) | [![A 200-hit combo under a single spotlight](.github/media/noir.webp)](.github/media/noir.webp) | [![A 400-hit combo on the neon rooftop](.github/media/rooftop.webp)](.github/media/rooftop.webp) |
| Parade · 128 BPM · 1:45 | Noir · 120 BPM · 1:46 | Rooftop · 144 BPM · 1:47 |

Each song has four charts. Start with **Easy ★3**, then take on **Normal ★5**, **Hard ★7** and **Oni ★8**.

<sub>The trailer and screenshots show the Windows v0.1.0 build with automated inputs. The game handles timing, scoring and hit feedback. See [NOTICE.md](NOTICE.md#original-songs-in-gdtaiko) for music, chart and artwork terms.</sub>

## Play on Windows

1. [Download GDTaiko v0.1.0 for Windows x64](https://github.com/psygames-lab/GDTaiko/releases/download/v0.1.0/GDTaiko-v0.1.0-windows-x86_64.zip). Extract the entire ZIP and keep `GDTaiko.exe` next to `GDTaiko.pck`.
2. Open `GDTaiko.exe`, choose **Play**, pick a song and difficulty, then choose **Start**. Press <kbd>Space</kbd> to begin.
3. Watch the target on the left. Hit <kbd>F</kbd> for a red center note and <kbd>J</kbd> for a blue rim note. Tap either key repeatedly on gold drumrolls.

**快速上手**　完整解压后打开 `GDTaiko.exe`，选曲和难度，按空格开始。红音符按 <kbd>F</kbd> 敲鼓面，蓝音符按 <kbd>J</kbd> 敲鼓边，黄条出现时连打任一键。

All 12 charts work offline. No account or song import is required. Optional research capture is available in source builds only.

---

## Development

GDTaiko is an independent Taiko rhythm game built in Godot. It uses OpenTaiko as a behavioral reference and implements gameplay in GDScript.

### Current Target

- Godot: `4.6.2.stable.official.71f334935`
- Runtime: Godot/GDScript
- Assets: original or explicitly audited before inclusion

<a id="current-phase-1-status"></a>

### Project status and gameplay rules

- Godot project is available and `project.godot` is configured.
- `res://scenes/Main.tscn` launches gameplay flow.
- Sample chart/audio/note placeholders exist under `assets/sample/` and `assets/notes/`.
- Controls: `F` (Don), `J` (Ka), `Space` (Start). During chart rests you can play either drum key freely and keep your combo.
- Red drumheads with a center dot mark center hits (Don). Blue drumheads with two arcs mark rim hits (Ka). All three stages use these markings. Notes slide out of the ink feeder at the right edge. Gold bars mark drumrolls: tap either key while the bar crosses the judgment line.
- Each tap on a yellow roll advances its own hit count and extends an existing combo. Normal Perfect/Good hits and yellow-roll taps earn 1% extra per prior combo, up to 1.50× at 50. The score caption shows the current combo multiplier.
- The top gauge measures performance across the selected chart. Each note has a limited share, including long notes. A miss breaks the combo and preserves the points and progress already earned. The clear mark is 60%. Good earns 90% of the corresponding Perfect meter gain. The meter streak bonus reaches 15%, while the score bonus reaches 50%.
- The comic stages give Perfect hits and combo milestones their own visual signatures. Scroll the song cards vertically, change difficulty with Left/Right, and pick a stage from the three illustrated previews. Song-folder artwork takes priority over the built-in comic jackets.

## Run

```powershell
& 'D:\Godot\Godot_v4.6.2-stable_win64_console.exe' --path .
```

The plain `godot` command is not currently on this machine's PATH.

## Optional PsyGodot Capture

GDTaiko remains an independent game. The optional integration sends gameplay
events to the shared PsyGodot framework through a game-specific bridge; scoring,
judgment rules, and the song clock remain owned by GDTaiko.

Capture is off by default. Enable it with:

```powershell
& 'D:\Godot\Godot_v4.6.2-stable_win64_console.exe' --path . -- --psygodot
```

The game-specific bridge lives in `scripts/telemetry/psygodot_bridge.gd`.
The shared framework is vendored unchanged in `addons/psygodot/`; see its
`UPSTREAM.md` before updating it. Events are buffered on the game thread and
serialized/written by a background worker. Output goes to `user://psygodot`
(`%APPDATA%/Godot/app_userdata/GDTaiko/psygodot` on Windows). Each song creates
a raw JSONL file and a session manifest with chart metadata and recording counts.
Check the manifest's `recording.complete` before analysis. Offline HED conversion
uses files generated from `telemetry/event_catalog.json`; event matching, marker
codes and HED annotations are maintained there once. Generated HED files remain
in `analysis/hed/`; they add no runtime HED processing. See its README for generation.

Focused integration verification:

```powershell
& 'D:\Godot\Godot_v4.6.2-stable_win64_console.exe' --headless --path . --script tests/telemetry/test_psygodot_integration.gd
```

This compares manual/replay judgments, score, gauge, and note state with capture
off and on. See `tools/telemetry_benchmark/` for reproducible rendered measurements.

### Recorded hit timing trial

Select the GDTaiko game window and application audio in OBS. Start the sibling
PsyGodot project's `calibration/serial_mock.py RECEIPTS.json`, set the game's
`PSYGODOT_TRIGGER_PORT` to the receiver port and `PSYGODOT_CALIBRATION` to the
completed calibration profile. Run the following with Godot 4.6.2 in a real window.

```powershell
godot --path . --windowed --resolution 1280x720 --max-fps 60 --script res://tests/telemetry/obs_hit_trial.gd
```

The trial plays the bundled sample song and injects five spaced drum actions.
Copy the receiver output to `received_markers.json` inside the new session in
`output/obs-hit-trial`. Run PsyGodot's `calibration/align_samples.py SESSION_DIR
SESSION_DIR/received_markers.json`, then `py tests/telemetry/verify_obs_hits.py
SESSION_DIR`. The verifier clicks each response in Chrome and compares the
displayed frame and mixed audio with the received stroke code. Results are
saved in `hit_validation.json`. Open the session's `bench.html` to review them.

## Local Music

Keep imported charts, music, covers, and song packs in `local_songs/` (ignored by
Git and excluded from exports). Do not force-add this directory. The built-in
songs are independent of your local music library.
See `docs/USER_SONG_IMPORT.md` and `docs/ASSET_AUDIT.md`.

## Tests

```powershell
& 'D:\Godot\Godot_v4.6.2-stable_win64_console.exe' --headless --path . -s res://tests/test_smoke.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64_console.exe' --headless --path . -s res://tests/chart/test_taiko_chart.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64_console.exe' --headless --path . -s res://tests/chart/test_tja_tokenizer.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64_console.exe' --headless --path . -s res://tests/chart/test_tja_parser.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64_console.exe' --headless --path . -s res://tests/gameplay/test_judge.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64_console.exe' --headless --path . -s res://tests/gameplay/test_scoring.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64_console.exe' --headless --path . -s res://tests/gameplay/test_song_clock.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64_console.exe' --headless --path . -s res://tests/gameplay/test_note_lane.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64_console.exe' --headless --path . -s res://tests/gameplay/test_gameplay_controller.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64_console.exe' --headless --path . -s res://tests/ui/test_hud.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64_console.exe' --headless --path . -s res://tests/app/test_main_scene.gd
```
