#!/usr/bin/env bash
# Install packages used by hyprland.lua and its companion desktop scripts.
set -euo pipefail

if (( EUID == 0 )); then
    echo "Run ./install.sh as your normal user; sudo is used when needed." >&2
    exit 1
fi
if ! command -v pacman >/dev/null || ! command -v sudo >/dev/null; then
    echo "This installer requires Arch Linux with pacman and sudo." >&2
    exit 1
fi

packages=(
    base-devel git
    hyprland hyprpaper hyprlock hypridle hyprpicker hyprpolkitagent
    xdg-desktop-portal-hyprland xdg-desktop-portal-gtk
    kitty thunar vim firefox rofi waybar swaync quickshell
    networkmanager network-manager-applet
    pipewire pipewire-audio pipewire-pulse wireplumber
    pamixer pavucontrol playerctl
    wl-clipboard cliphist grim slurp swappy
    imagemagick jq bc socat lua brightnessctl yad
    libnotify xdg-utils xdg-user-dirs
    gsettings-desktop-schemas sound-theme-freedesktop
    libqalculate python-requests python-pyquery
    qt5ct qt6ct qt5-wayland qt6-wayland kvantum
    ttf-jetbrains-mono-nerd ttf-fantasque-nerd noto-fonts-emoji
    nwg-look nwg-displays cava mpv ffmpeg yt-dlp
    btop nvtop gnome-system-monitor pacman-contrib zsh
)
aur_packages=(wallust wlogout ttf-victor-mono mpvpaper)

sudo pacman -Syu --needed "${packages[@]}"

if command -v paru >/dev/null; then
    aur_helper=paru
elif command -v yay >/dev/null; then
    aur_helper=yay
else
    # makepkg must run as the normal user; it invokes sudo for installation.
    build_dir=$(mktemp -d)
    trap 'rm -rf -- "$build_dir"' EXIT
    git clone https://aur.archlinux.org/yay.git "$build_dir/yay"
    (cd "$build_dir/yay" && makepkg -si)
    aur_helper=yay
fi
"$aur_helper" -S --needed "${aur_packages[@]}"

xdg-user-dirs-update
cat <<'EOF'
Package installation complete.
Enable NetworkManager if it will manage your network:
  sudo systemctl enable --now NetworkManager
Copy the companion app configs, wallpapers, and GTK/icon/cursor/Kvantum themes.
Quickshell also needs a shell.qml; the existing color JSON alone is insufficient.
The Zsh theme picker needs an existing Oh My Zsh installation.
ASUS tools and GPU drivers must be installed for your specific hardware.
Review the NVIDIA environment variables and monitor names before logging in.
EOF
