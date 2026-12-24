#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."
swift build -c release
app="$PWD/dist/TextSnap.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
bin_dir="$(swift build -c release --show-bin-path)"
cp "$bin_dir/TextSnap" "$app/Contents/MacOS/TextSnap"
swift scripts/generate-icon.swift dist/TextSnap.iconset
iconutil -c icns dist/TextSnap.iconset -o "$app/Contents/Resources/TextSnap.icns"
cp Resources/Info.plist "$app/Contents/Info.plist"
# Prefer an available development certificate so the designated requirement stays
# stable across rebuilds. Ad hoc signatures otherwise bind permission to one binary.
identity="${SIGNING_IDENTITY:-}"
if [[ -z "$identity" ]]; then
    identity="$(security find-identity -v -p codesigning | awk '/"Apple Development:/ { print $2; exit }')"
fi
codesign --force --sign "${identity:--}" --identifier com.kudium.textsnap "$app"
codesign --verify --strict "$app"
print "Built $app"
