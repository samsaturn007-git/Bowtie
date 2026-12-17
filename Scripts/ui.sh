#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
swiftc -target arm64-apple-macosx14.0 -swift-version 5 -whole-module-optimization Sources/*.swift -o .build/Bowtie
