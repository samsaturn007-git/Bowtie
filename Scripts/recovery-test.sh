#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
fixture=$(mktemp -d "$PWD/.build/recovery.XXXXXX")
trap 'rm -rf "$fixture"' EXIT
cp Tests/engine_fixture.py "$fixture/BowtieWindows"
chmod +x "$fixture/BowtieWindows"
swiftc -swift-version 5 -whole-module-optimization -target arm64-apple-macosx14.0 -D BOWTIE_RECOVERY_TEST \
  Sources/{Engine,Commands,WindowClient,Strip,Settings,Arrangements,Session}.swift Tests/Recovery.swift -o "$fixture/test-recovery"
"$fixture/test-recovery" "$fixture"
