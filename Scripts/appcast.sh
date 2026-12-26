#!/bin/bash
# Prepare and verify a release locally. Publishing is a separate step.
set -euo pipefail
cd "$(dirname "$0")/.."
Scripts/sparkle.sh
account=app.bowtie.mac
plist=dist/Bowtie.app/Contents/Info.plist
version=$(plutil -extract CFBundleShortVersionString raw "$plist")
[[ "$version" =~ ^[0-9]+(\.[0-9]+){2}$ ]]
codesign --verify --deep --strict dist/Bowtie.app
key=$(.build/sparkle/bin/generate_keys --account "$account" -p)
if [[ "$key" != "$(plutil -extract SUPublicEDKey raw "$plist")" ]]; then
  echo "This Keychain does not contain the Bowtie release key." >&2
  exit 1
fi
folder=$(mktemp -d .build/feed.XXXXXX)
trap 'rm -rf "$folder"' EXIT
cp dist/Bowtie.zip "$folder/Bowtie-$version.zip"
.build/sparkle/bin/generate_appcast --account "$account" --maximum-deltas 0 \
  --download-url-prefix "https://github.com/samsaturn007-git/Bowtie/releases/download/v$version/" "$folder"
.build/sparkle/bin/sign_update --account "$account" --verify "$folder/appcast.xml"
[[ "$(xmllint --xpath 'string(//channel/*[local-name()="bundleIdentifier"])' "$folder/appcast.xml")" == "$account" ]]
[[ "$(xmllint --xpath 'string(//item/*[local-name()="version"])' "$folder/appcast.xml")" == "$(plutil -extract CFBundleVersion raw "$plist")" ]]
signature=$(xmllint --xpath 'string(//enclosure/@*[local-name()="edSignature"])' "$folder/appcast.xml")
test -n "$signature"
.build/sparkle/bin/sign_update --account "$account" --verify "$folder/Bowtie-$version.zip" "$signature"
cp "$folder/appcast.xml" "$folder/Bowtie-$version.zip" dist/
echo "Upload dist/Bowtie-$version.zip with release v$version before copying dist/appcast.xml to docs/."
