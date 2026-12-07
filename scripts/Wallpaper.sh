#!/bin/bash
# Apply an image on the focused monitor, persist it, and update Wallust colors.
set -euo pipefail
scriptsDir="$HOME/.config/hypr/scripts"
effectsDir="$HOME/.config/hypr/wallpaper_effects"
mkdir -p "$effectsDir/hyprpaper"
exec 9>"$effectsDir/hyprpaper/.lock"
flock 9

converted=""
trap '[[ -z "$converted" ]] || rm -f -- "$converted"' EXIT
startup=false
preserve_original=false
if [[ ${1:-} == --startup ]]; then
    startup=true
elif [[ ${1:-} == --effect ]]; then
    preserve_original=true
    shift
fi
if ! $startup; then
    image=$(realpath -e -- "${1:?Usage: Wallpaper.sh [--effect] <image> [monitor], or --startup}")
    [[ -f "$image" && -r "$image" ]] || { echo "Unreadable image: $image" >&2; exit 1; }
    # shortcut: IPC cannot escape commas or newlines in image paths, rename such files before use.
    [[ "$image" != *[,$'\n']* ]] || { echo "Wallpaper paths cannot contain commas or newlines" >&2; exit 1; }
    monitor=${2:-$(hyprctl -j monitors | jq -er '.[] | select(.focused) | .name')}
    [[ "$monitor" =~ ^[[:alnum:]_.:-]+$ ]] || { echo "Invalid monitor: $monitor" >&2; exit 1; }
    case "${image,,}" in
        *.gif|*.tif|*.tiff|*.pnm|*.tga|*.farbfeld)
            # shortcut: Hyprpaper displays still images, use mpvpaper when animation is needed.
            converted=$(mktemp "$effectsDir/.converted.XXXXXX.png")
            magick "$image[0]" "$converted"
            image=$converted
            ;;
    esac
fi

# Use one include: Hyprpaper 0.8.4 rejects wildcard source paths.
selections=$(mktemp "$effectsDir/.hyprpaper.XXXXXX")
shopt -s nullglob
configs=("$effectsDir/hyprpaper/"*.conf)
if (( ${#configs[@]} )); then cat "${configs[@]}" > "$selections"; fi
mv -- "$selections" "$effectsDir/hyprpaper.conf"
log="${XDG_RUNTIME_DIR:-/tmp}/hyprpaper-$UID.log"
if ! pgrep -x hyprpaper >/dev/null; then
    hyprpaper >"$log" 2>&1 9>&- &
fi
ready=false
for ((attempt = 0; attempt < 50; attempt++)); do
    if hyprctl hyprpaper listactive >/dev/null 2>&1; then ready=true; break; fi
    sleep 0.1
done
if ! $ready; then
    echo "Hyprpaper IPC did not become ready. Daemon log: $log" >&2
    [[ ! -f "$log" ]] || tail -n 20 "$log" >&2
    exit 1
fi

if ! $startup; then
    hyprctl hyprpaper wallpaper "$monitor,$image,cover"
    snapshot=$(mktemp "$effectsDir/hyprpaper/.image.XXXXXX")
    cp -- "$image" "$snapshot"
    mv -- "$snapshot" "$effectsDir/hyprpaper/$monitor.wallpaper"
    saved=$(mktemp "$effectsDir/hyprpaper/.selection.XXXXXX")
    printf 'wallpaper {\n    monitor = %s\n    path = %s\n    fit_mode = cover\n}\n' "$monitor" "$effectsDir/hyprpaper/$monitor.wallpaper" > "$saved"
    mv -- "$saved" "$effectsDir/hyprpaper/$monitor.conf"
    cat "$effectsDir/hyprpaper/"*.conf > "$effectsDir/hyprpaper.conf"
    if [[ -n "$converted" ]]; then
        image="$effectsDir/hyprpaper/$monitor.wallpaper"
        hyprctl hyprpaper wallpaper "$monitor,$image,cover"
    fi
    if ! $preserve_original && [[ "$image" != "$effectsDir/.wallpaper_current" ]]; then
        cp -- "$image" "$effectsDir/.wallpaper_current"
    fi
fi
# Stop the replaced renderers only after Hyprpaper is ready.
for daemon in swww-daemon awww-daemon mpvpaper swaybg; do pkill -x "$daemon" 2>/dev/null || true; done
if $startup; then
    "$scriptsDir/WallustSwww.sh"
else
    "$scriptsDir/WallustSwww.sh" "$image"
fi
