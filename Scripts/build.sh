#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export SDKROOT="$(xcrun --sdk macosx --show-sdk-path)"
swift build -c release -Xswiftc -DAPP_BUNDLE -Xswiftc -gnone
out="${DIST_DIR:-dist}"
app="$out/Bloody Typo.app"
mkdir -p "$app/Contents/"{MacOS,Resources}
cp .build/release/BloodyTypo "$app/Contents/MacOS/"
cp Sources/BloodyTypo/Resources/* "$app/Contents/Resources/"
cp Scripts/Info.plist "$app/Contents/"
swift Scripts/icon.swift
iconutil -c icns .build/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"
codesign --force --sign "${SIGN_IDENTITY:--}" --options runtime "$app"
codesign --verify --strict "$app"
ditto -c -k --norsrc --noextattr --keepParent "$app" "$out/Bloody-Typo-$(uname -m).zip"
echo "Ready: $app"
