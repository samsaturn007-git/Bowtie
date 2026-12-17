#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build dist
Scripts/engine.sh
if [[ ! -e Resources/Bowtie.icns || Scripts/Icon.swift -nt Resources/Bowtie.icns ]]; then
    mkdir -p .build/Bowtie.iconset
    swiftc -target arm64-apple-macosx14.0 Scripts/Icon.swift -o .build/makeicon
    .build/makeicon .build/Bowtie.iconset
    iconutil -c icns .build/Bowtie.iconset -o Resources/Bowtie.icns
fi
Scripts/ui.sh
Scripts/package.sh
