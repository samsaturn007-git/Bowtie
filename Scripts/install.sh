#!/bin/bash
# Install the tested package without merging obsolete resources into it.
set -euo pipefail
cd "$(dirname "$0")/.."
src="$PWD/dist/Bowtie.app"
target="/Applications/Bowtie.app"
check_bundle() {
    [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$1/Contents/Info.plist")" == app.bowtie.mac ]] ||
        { echo "Unexpected application at $1" >&2; exit 1; }
    codesign --verify --deep --strict "$1"
}
check_bundle "$src"
if pgrep -x Bowtie >/dev/null || pgrep -x BowtieWindows >/dev/null; then
    echo 'Quit Bowtie from its menu bar first so it can restore your windows.' >&2
    exit 1
fi
if [[ -e "$target" ]]; then
    check_bundle "$target"
    mkdir -p .build
    backup="$(mktemp -d "$PWD/.build/previous.XXXXXX")/Bowtie.zip"
    ditto -c -k --keepParent "$target" "$backup"
    unzip -tq "$backup"
    echo "Saved previous version in $backup"
fi
stage="$(mktemp -d /Applications/.bowtie.XXXXXX)"
trap 'rmdir "$stage" 2>/dev/null || true' EXIT
ditto "$src" "$stage/Bowtie.app"
check_bundle "$stage/Bowtie.app"
if [[ -e "$target" ]]; then
    mv "$target" "$stage/previous.app"
fi
if ! mv "$stage/Bowtie.app" "$target"; then
    if [[ -e "$stage/previous.app" ]]; then mv "$stage/previous.app" "$target"; fi
    exit 1
fi
check_bundle "$target"
cmp "$src/Contents/MacOS/Bowtie" "$target/Contents/MacOS/Bowtie"
if [[ -e "$stage/previous.app" ]]; then rm -rf "$stage/previous.app"; fi
echo "Installed Bowtie $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$target/Contents/Info.plist") at $target"
