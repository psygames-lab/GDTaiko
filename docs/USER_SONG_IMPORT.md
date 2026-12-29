# User Song Import

GDTaiko includes Block Party Beat, Rooftop Rush and Midnight Alibi.
For local development, place your own
`.tja` charts and matching audio files in the project-local ignored folder:

```text
local_songs/
```

This folder is scanned as `res://local_songs` and is ignored by git.

Windows releases also scan the per-user folder below
(`%APPDATA%/Godot/app_userdata/GDTaiko/songs`). No files are installed
there by the game. Identical playtest copies at the original folder names
are preferred over bundled entries to retain their score keys.

```text
user://songs/
```

Recommended folder layout:

```text
local_songs/My Song/
  chart.tja
  song.ogg
```

The `.tja` `WAVE:` field should point to the audio file in the same folder:

```text
TITLE:My Song
WAVE:song.ogg
#START
1000,
#END
```

One `.tja` may contain multiple `COURSE` blocks that share the same `WAVE`.
Song select will show each course as a selectable difficulty.

Set `DEMOSTART` to the time in seconds where the song's hook begins in the
audio file. With a missing, zero or out-of-range cue, the picker tries the
first later GOGO section, then a point 35% into the recording. The automatic
cue leaves at least 12 seconds to play, or plays a shorter clip in full.

The **Stage** selector previews the artwork for the selected song. **Auto**
uses the selected course's `GENRE`. Jazz and blues select the noir club.
Marching band and festival select the street parade. For empty or
unrecognized tags (including `Generated`), the song folder name assigns a
repeatable rooftop, parade, or noir stage. Choosing a stage manually remembers
it for that song folder and all its difficulties. Choose **Auto** to follow
the chart again.

Songs with a missing `WAVE` audio file still appear in song select, but gameplay
launch is blocked until the expected audio file is added.

For generated or converted songs whose redistribution license is not confirmed,
keep the `.tja` and audio under `local_songs/` instead of committing them to the
repository.
