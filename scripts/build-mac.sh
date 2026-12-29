#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
swift build -c release
app=build/VOIDWARD.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" .build/VOIDWARD.iconset
swift Mac/Icon.swift
iconutil -c icns .build/VOIDWARD.iconset -o "$app/Contents/Resources/VOIDWARD.icns"
cp Mac/Info.plist "$app/Contents/Info.plist"
cp .build/release/VOIDWARD "$app/Contents/MacOS/VOIDWARD"
# Remove linker debug records containing absolute source and object paths.
strip -S "$app/Contents/MacOS/VOIDWARD"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict "$app"
echo "$app"
