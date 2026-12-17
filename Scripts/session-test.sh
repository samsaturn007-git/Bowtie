#!/bin/bash
# Explicit opt-in for a desktop containing only the test windows.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -f .build/test-frames.json && ! -f .build/test-frames.json.finish ]] && pgrep -x BowtieTestWindows >/dev/null; then
    echo 'An existing fixture is running. Use python3 -B Tests/session.py to test it.' >&2
    exit 1
fi
Scripts/transport-test.sh "$PWD/dist/Bowtie.app/Contents/Helpers/BowtieWindows"
trap 'touch .build/test-frames.json.finish' EXIT
Tests/windows.sh
sleep 5
python3 -B Tests/session.py
