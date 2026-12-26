#!/bin/bash
# Capture commands instead of posting URL events to any installed copy.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
temp=$(mktemp -d .build/automation.XXXXXX)
trap 'rm -rf "$temp"' EXIT
sed 's|^/usr/bin/open .*|print -r -- "$url"|' Scripts/bowtiectl > "$temp/bowtiectl"
chmod +x "$temp/bowtiectl"
export BOWTIE_CTL="$PWD/$temp/bowtiectl"
for verb in palette overview scratchpad; do
  [[ "$(Raycast/bowtie-"$verb".sh)" == "bowtie://$verb" ]]
done
[[ "$(Raycast/bowtie-focus.sh)" == 'bowtie://zen' ]]
[[ "$(Raycast/bowtie-workspace.sh 12)" == 'bowtie://workspace?index=12' ]]
[[ "$("$BOWTIE_CTL" width 0.45)" == 'bowtie://width?ratio=0.45' ]]
[[ "$("$BOWTIE_CTL" layout 2+1)" == 'bowtie://layout?name=2+1' ]]
if Raycast/bowtie-workspace.sh '1&foo=bar' 2>/dev/null; then exit 1; fi
if "$BOWTIE_CTL" invalid >/dev/null; then exit 1; fi
echo 'Five Raycast commands, layout, width and rejection checks passed.'
