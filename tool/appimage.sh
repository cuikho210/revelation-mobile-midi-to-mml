#!/usr/bin/env bash
set -euo pipefail

# Keep the executable beside the lib and data directories used by Flutter.
bundle=build/linux/x64/release/bundle
test -x "$bundle/midi_to_mml"
test -f "$bundle/lib/libapp.so"
appdir=$(mktemp -d)
trap 'rm -rf "$appdir"' EXIT
cp -a "$bundle/." "$appdir/"
ln -s midi_to_mml "$appdir/AppRun"
cp icon.png "$appdir/midi_to_mml.png"
cat >"$appdir/midi_to_mml.desktop" <<'DESKTOP'
[Desktop Entry]
Name=MIDI to MML
Exec=midi_to_mml
Icon=midi_to_mml
Type=Application
Categories=AudioVideo;Audio;Music;
Terminal=false
DESKTOP
desktop-file-validate "$appdir/midi_to_mml.desktop"
ARCH=x86_64 APPIMAGE_EXTRACT_AND_RUN=1 appimagetool "$appdir" "${1:?Specify the output AppImage path}"
