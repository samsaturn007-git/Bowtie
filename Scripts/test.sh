#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
swiftc -swift-version 5 -whole-module-optimization -target arm64-apple-macosx14.0 Sources/{Commands,Strip,Settings,Arrangements}.swift Tests/main.swift -o .build/tests
.build/tests "$@"
