#!/bin/bash
# Keep the filename for existing refresh/menu callers; wallpapers now use Hyprpaper.
set -euo pipefail
image=${1:-$HOME/.config/rofi/.current_wallpaper}
if [[ $# == 0 && ! -f "$image" ]]; then image="$HOME/.config/hypr/wallpaper_effects/.wallpaper_current"; fi
image=$(realpath -e -- "$image")
[[ -f "$image" && -r "$image" ]] || { echo "Unreadable wallpaper: $image" >&2; exit 1; }
mkdir -p "$HOME/.config/rofi"
ln -sfn -- "$image" "$HOME/.config/rofi/.current_wallpaper"
if command -v wallust >/dev/null 2>&1; then
    wallust run "$image" -s
    hyprctl reload config-only
else
    echo "Wallpaper applied; install Wallust to generate matching UI colors." >&2
fi
