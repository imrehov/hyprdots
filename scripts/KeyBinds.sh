#!/bin/bash
# /* ---- 💫 https://github.com/JaKooLit 💫 ---- */  ##
# searchable enabled keybinds using rofi

# kill yad to not interfere with this binds
pkill yad || true

# check if rofi is already running
if pidof rofi > /dev/null; then
  pkill rofi
fi

rofi_theme="$HOME/.config/rofi/config-keybinds.rasi"
msg='Clicking or pressing ENTER will have no function'
keybinds=$(hyprctl -j binds | jq -r '.[] | "\(.modmask | [if . % 128 >= 64 then "SUPER" else empty end, if . % 8 >= 4 then "CTRL" else empty end, if . % 16 >= 8 then "ALT" else empty end, if . % 2 == 1 then "SHIFT" else empty end] | join(" + ")) + \(.key)\(if .keycode > 0 then "code:" + (.keycode|tostring) else "" end): \(.description // .dispatcher) \(.arg)"')

# check for any keybinds to display
if [[ -z "$keybinds" ]]; then
    echo "no keybinds found."
    exit 1
fi

# use rofi to display the keybinds with the modified content
echo "$keybinds" | rofi -dmenu -i -config "$rofi_theme" -mesg "$msg"