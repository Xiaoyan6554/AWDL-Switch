#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app='AWDL 开关.app'
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
plutil -lint Info.plist
cp Info.plist "$app/Contents/"
swift icon.swift
iconutil -c icns Switch.iconset -o "$app/Contents/Resources/Switch.icns"
swiftc -target arm64-apple-macos13.0 -O main.swift -o "$app/Contents/MacOS/AWDLSwitch"
codesign --force --sign - --options runtime --timestamp=none "$app"
codesign --verify --strict --verbose=2 "$app"
"$app/Contents/MacOS/AWDLSwitch" --self-test
