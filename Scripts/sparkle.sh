#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=2.11.1
checksum=d1ab0b72bb04127d1bc3c530a65521a69399149c772d18937e4b5a18a73ade98
dest=".build/sparkle-$version"
if [[ ! -d "$dest/Sparkle.framework" ]]; then
  mkdir -p .build
  temp=$(mktemp -d .build/sparkle.XXXXXX)
  trap 'rm -rf "$temp"' EXIT
  curl --fail --location --retry 3 -o "$temp/sparkle.tar.xz" "https://github.com/sparkle-project/Sparkle/releases/download/$version/Sparkle-$version.tar.xz"
  echo "$checksum  $temp/sparkle.tar.xz" | shasum -a 256 -c -
  mkdir "$temp/dist"
  tar -xJf "$temp/sparkle.tar.xz" -C "$temp/dist"
  mv "$temp/dist" "$dest"
fi
ln -sfn "sparkle-$version" .build/sparkle
