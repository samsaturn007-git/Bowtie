#!/bin/zsh
# @raycast.schemaVersion 1
# @raycast.title Switch Bowtie Workspace
# @raycast.mode silent
# @raycast.packageName Bowtie
# @raycast.icon 🎀
# @raycast.argument1 {"type":"text","placeholder":"Workspace number"}

set -euo pipefail
exec "${BOWTIE_CTL:-/Applications/Bowtie.app/Contents/Resources/bowtiectl}" workspace "$1"
