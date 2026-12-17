#!/bin/bash
# Compile the upstream gesture harness against Bowtie's patched checkout.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -d "$PWD/.build/rustup/toolchains/stable-aarch64-apple-darwin/bin" ]]; then
  export PATH="$PWD/.build/rustup/toolchains/stable-aarch64-apple-darwin/bin:$PATH"
fi
cd .build/engine
cargo rustc --locked -j 3 --no-default-features --profile fast-release --bin paneru -- -C debuginfo=0 -C opt-level=0 --test -o "$PWD/../gesture-tests"
export HOME="$PWD/../test-home"
mkdir -p "$HOME"
export PANERU_MACH_SERVICE="app.bowtie.test.$$"
../gesture-tests --test-threads=3 "$@"
