#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
out="${OUTPUT_DIR:-dist}"
app="$out/Bowtie.app"
mkdir -p "$app/Contents/"{MacOS,Helpers,Resources}
cp Resources/Info.plist "$app/Contents"
cp Resources/Bowtie.icns "$app/Contents/Resources"
cp LICENSE "$app/Contents/Resources/Bowtie-LICENSE.txt"
cp .build/engine/LICENSE.txt "$app/Contents/Resources/Paneru.txt"
cp Resources/Coast.png Resources/Guide.txt Engine/ThirdPartyNotices.txt Scripts/bowtiectl "$app/Contents/Resources"
cp .build/Bowtie "$app/Contents/MacOS/"
cp .build/engine/target/fast-release/paneru "$app/Contents/Helpers/BowtieWindows"
strip -x "$app/Contents/Helpers/BowtieWindows"
codesign --force --sign - --identifier app.bowtie.mac.windows "$app/Contents/Helpers/BowtieWindows"
codesign --force --sign - "$app"
codesign --verify --deep --strict --verbose "$app"
ditto -c -k --sequesterRsrc --keepParent "$app" "$out/Bowtie.zip"
