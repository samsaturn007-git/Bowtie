#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swiftc -target arm64-apple-macosx14.0 -swift-version 5 -whole-module-optimization Sources/[A-Z]*.swift Tests/Preview.swift -o .build/Preview
.build/Preview "$@"
