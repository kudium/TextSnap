#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."

# Build both architectures without changing the locally installed app's identity.
for architecture in arm64 x86_64; do
    swift build -c release --scratch-path ".build/release-$architecture" \
        --triple "$architecture-apple-macosx14.0"
done

release_dir="$PWD/dist/release"
app="$release_dir/TextSnap.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
arm_bin="$(swift build -c release --scratch-path .build/release-arm64 --triple arm64-apple-macosx14.0 --show-bin-path)"
intel_bin="$(swift build -c release --scratch-path .build/release-x86_64 --triple x86_64-apple-macosx14.0 --show-bin-path)"
lipo -create "$arm_bin/TextSnap" "$intel_bin/TextSnap" -output "$app/Contents/MacOS/TextSnap"
swift scripts/generate-icon.swift dist/TextSnap.iconset
iconutil -c icns dist/TextSnap.iconset -o "$app/Contents/Resources/TextSnap.icns"
cp Resources/Info.plist "$app/Contents/Info.plist"

identity="${SIGNING_IDENTITY:-}"
if [[ -z "$identity" ]]; then
    identity="$(security find-identity -v -p codesigning | awk '/"Developer ID Application:/ { print $2; exit }')"
fi
if [[ -z "$identity" ]]; then
    print -u2 "A Developer ID Application certificate is required. Set SIGNING_IDENTITY to select one."
    exit 1
fi
codesign --force --sign "$identity" --options runtime --timestamp --identifier com.kudium.textsnap "$app"
codesign --verify --strict "$app"
"$app/Contents/MacOS/TextSnap" --self-test

archive="$release_dir/TextSnap-0.1.0-universal-macOS.zip"
ditto -c -k --keepParent "$app" "$archive"
# Supply NOTARY_PROFILE only when notarytool credentials have been stored locally.
if [[ -n "${NOTARY_PROFILE:-}" ]]; then
    xcrun notarytool submit "$archive" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$app"
    xcrun stapler validate "$app"
    ditto -c -k --keepParent "$app" "$archive"
fi
cd "$release_dir"
shasum -a 256 "${archive:t}" > SHA256SUMS.txt
print "Release archive: $archive"
