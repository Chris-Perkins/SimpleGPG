#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="SimpleGPG.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
swiftc -swift-version 5 -target "$(uname -m)-apple-macosx14.0" -O Sources/*.swift -o "$app/Contents/MacOS/SimpleGPG"
cp Resources/Info.plist "$app/Contents/"
cp Resources/*.icns Resources/*.png "$app/Contents/Resources/"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
