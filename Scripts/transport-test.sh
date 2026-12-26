#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swiftc -target arm64-apple-macosx14.0 -swift-version 5 -whole-module-optimization Sources/{Engine,Commands,WindowClient,Strip,Settings,Arrangements,Session}.swift Tests/Transport.swift -o .build/test-transport
.build/test-transport "$@"
