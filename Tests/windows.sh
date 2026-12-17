#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
dir=.build/BowtieTestWindows.app/Contents
mkdir -p "$dir/MacOS"
if [[ ! -x "$dir/MacOS/BowtieTestWindows" || Tests/Windows.swift -nt "$dir/MacOS/BowtieTestWindows" ]]; then
  swiftc -target arm64-apple-macosx14.0 -swift-version 5 Tests/Windows.swift -o "$dir/MacOS/BowtieTestWindows"
fi
cat > "$dir/Info.plist" <<'PLIST'
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>app.bowtie.testwindows</string>
<key>CFBundleName</key><string>BowtieTestWindows</string>
<key>CFBundleExecutable</key><string>BowtieTestWindows</string>
<key>CFBundlePackageType</key><string>APPL</string>
</dict></plist>
PLIST
codesign -f -s - .build/BowtieTestWindows.app
rm -f .build/test-frames.json .build/test-frames.json.finish
open .build/BowtieTestWindows.app --args "$PWD/.build/test-frames.json"
