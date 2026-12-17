#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
Scripts/transport-test.sh "$PWD/dist/Bowtie.app/Contents/Helpers/BowtieWindows"
trap 'touch .build/test-frames.json.finish' EXIT
Tests/windows.sh
sleep 5
python3 -B Tests/targeted.py
