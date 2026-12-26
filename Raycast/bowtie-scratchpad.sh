#!/bin/zsh
# @raycast.schemaVersion 1
# @raycast.title Toggle Bowtie Scratchpad
# @raycast.mode silent
# @raycast.packageName Bowtie
# @raycast.icon 🎀

set -euo pipefail
exec "${BOWTIE_CTL:-/Applications/Bowtie.app/Contents/Resources/bowtiectl}" scratchpad
