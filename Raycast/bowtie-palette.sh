#!/bin/zsh
# @raycast.schemaVersion 1
# @raycast.title Bowtie Command Palette
# @raycast.mode silent
# @raycast.packageName Bowtie
# @raycast.icon 🎀

set -euo pipefail
exec "${BOWTIE_CTL:-/Applications/Bowtie.app/Contents/Resources/bowtiectl}" palette
