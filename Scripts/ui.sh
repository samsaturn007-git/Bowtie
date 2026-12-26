#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
Scripts/sparkle.sh
swiftc -F .build/sparkle -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks -target arm64-apple-macosx14.0 -swift-version 5 -whole-module-optimization Sources/*.swift -o .build/Bowtie
