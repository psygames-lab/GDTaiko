# Release

## Windows

GDTaiko currently targets Godot `4.6.2.stable.official`.

Create the output directory before exporting:

```powershell
New-Item -ItemType Directory -Force builds\windows
```

Build the Windows release preset:

```powershell
& 'D:\Godot\Godot_v4.6.2-stable_win64_console.exe' --headless --path . --import
& 'D:\Godot\Godot_v4.6.2-stable_win64_console.exe' --headless --path . --export-release "Windows Desktop" builds\windows\GDTaiko.exe
```

Use a clean checkout and match project and PE versions to the release tag.
Validate docs/ASSET_AUDIT.md and the nine song hashes before export. Check that
the PCK contains exactly the three reviewed songs, their jackets and the
default theme; exclude samples, private libraries and research addons.

Ship GDTaiko.exe and GDTaiko.pck together with LICENSE, NOTICE.md,
assets/fonts/OFL.txt and Godot's [LICENSE.txt](https://github.com/godotengine/godot/blob/4.6.2-stable/LICENSE.txt)
and [COPYRIGHT.txt](https://github.com/godotengine/godot/blob/4.6.2-stable/COPYRIGHT.txt)
prefixed with GODOT-. Test the extracted ZIP with fresh and populated user
directories. Publish the Windows x64 ZIP and its SHA-256 alongside the tag.
Never ship test scripts or local overrides. Build outputs are ignored under `builds/`.
