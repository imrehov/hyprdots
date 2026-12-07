#!/bin/bash
# Random image on the focused monitor (CTRL ALT W).
set -euo pipefail
wallDIR=${1:-"$HOME/Pictures/wallpapers"}
SCRIPTSDIR="$HOME/.config/hypr/scripts"
[[ -d "$wallDIR" ]] || { echo "Wallpaper directory not found: $wallDIR" >&2; exit 1; }
mapfile -d '' -t images < <(find -L "$wallDIR" -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' -o -iname '*.bmp' -o -iname '*.gif' -o -iname '*.tiff' -o -iname '*.jxl' \) -print0)
(( ${#images[@]} )) || { echo "No images found in $wallDIR" >&2; exit 1; }
"$SCRIPTSDIR/Wallpaper.sh" "${images[RANDOM % ${#images[@]}]}"
"$SCRIPTSDIR/Refresh.sh"
