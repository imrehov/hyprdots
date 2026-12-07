#!/bin/bash
# Change the focused monitor's wallpaper every 30 minutes.
set -euo pipefail
[[ $# == 1 && -d $1 ]] || { echo "Usage: $0 <image directory>" >&2; exit 1; }
while true; do
    "$HOME/.config/hypr/UserScripts/WallpaperRandom.sh" "$1"
    sleep 1800
done
