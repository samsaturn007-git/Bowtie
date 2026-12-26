#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
mkdir -p .build
rev=b23d219c1158eaa16695014aab3fb8ecbaf396c3
if [[ ! -d .build/engine/.git ]]; then
    git init -q .build/engine
    git -C .build/engine fetch --depth 1 https://github.com/karinushka/paneru.git "$rev"
    git -C .build/engine checkout --detach FETCH_HEAD
fi
cd .build/engine
[[ "$(git rev-parse HEAD)" == "$rev" ]] || { echo "Unexpected engine revision" >&2; exit 1; }
if git apply --check "$root/Engine/Bowtie.patch" 2>/dev/null; then
    git apply "$root/Engine/Bowtie.patch"
else
    git apply --check --reverse "$root/Engine/Bowtie.patch"
fi
if git apply --check "$root/Engine/Displays.patch" 2>/dev/null; then
    git apply "$root/Engine/Displays.patch"
else
    git apply --check --reverse "$root/Engine/Displays.patch"
fi
cmp -s "$root/Engine/bridge.rs" src/bridge.rs || cp "$root/Engine/bridge.rs" src/bridge.rs
if [[ -d "$root/.build/rustup/toolchains/stable-aarch64-apple-darwin/bin" ]]; then
    export PATH="$root/.build/rustup/toolchains/stable-aarch64-apple-darwin/bin:$PATH"
fi
cargo rustc -j 3 --locked --no-default-features --bin paneru --profile fast-release -- -C opt-level=1 -C debuginfo=0
