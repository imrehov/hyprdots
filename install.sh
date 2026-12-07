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
    base-devel git curl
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
    qt5ct qt6ct qt5-wayland qt6-wayland kvantum kvantum-qt5 hyprland-qt-support
    ttf-jetbrains-mono-nerd ttf-fantasque-nerd noto-fonts-emoji
    nwg-look nwg-displays cava mpv ffmpeg yt-dlp
    btop nvtop gnome-system-monitor pacman-contrib
    zsh zsh-completions fastfetch lsd fzf
    gvfs gvfs-mtp tumbler bluez bluez-utils blueman
)
aur_packages=(
    wallust wlogout ttf-victor-mono mpvpaper
    flat-remix-gtk flat-remix bibata-cursor-theme-bin
    kvantum-theme-catppuccin-git
)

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

# The theme picker and the existing .zshrc expect this exact location.
if [[ ! -e "$HOME/.oh-my-zsh" ]]; then
    git clone --depth=1 https://github.com/ohmyzsh/ohmyzsh.git "$HOME/.oh-my-zsh"
fi
for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
    plugin_dir="$HOME/.oh-my-zsh/custom/plugins/$plugin"
    if [[ ! -e "$plugin_dir" ]]; then
        git clone --depth=1 "https://github.com/zsh-users/$plugin.git" "$plugin_dir"
    fi
done
if [[ ! -e "$HOME/.zshrc" ]]; then
    cp "$HOME/.oh-my-zsh/templates/zshrc.zsh-template" "$HOME/.zshrc"
    sed -i 's/^plugins=(git)$/plugins=(git archlinux zsh-autosuggestions zsh-syntax-highlighting)/' "$HOME/.zshrc"
fi

# DarkLight.sh searches these legacy user directories rather than /usr/share.
mkdir -p "$HOME/.themes" "$HOME/.icons"
for theme in Flat-Remix-GTK-Blue-Dark Flat-Remix-GTK-Blue-Light; do
    if [[ -d "/usr/share/themes/$theme" && ! -e "$HOME/.themes/$theme" && ! -L "$HOME/.themes/$theme" ]]; then
        ln -s "/usr/share/themes/$theme" "$HOME/.themes/$theme"
    fi
done
for theme in Flat-Remix-Blue-Dark Flat-Remix-Blue-Light Bibata-Modern-Ice; do
    if [[ -d "/usr/share/icons/$theme" && ! -e "$HOME/.icons/$theme" && ! -L "$HOME/.icons/$theme" ]]; then
        ln -s "/usr/share/icons/$theme" "$HOME/.icons/$theme"
    fi
done

xdg-user-dirs-update
cat <<'EOF'
Package installation complete.
Enable NetworkManager if it will manage your network:
  sudo systemctl enable --now NetworkManager
Copy the companion app configs and wallpapers, including ~/.config/rofi.
For an exact appearance, also copy your original ~/.config/Kvantum themes.
Quickshell also needs a shell.qml; the existing color JSON alone is insufficient.
Oh My Zsh and its plugins are installed; an existing .zshrc was preserved.
To make Zsh your login shell, run: chsh -s /usr/bin/zsh
Copy custom Zsh themes and ~/.config/fastfetch to match the original terminal.
Enable Bluetooth if needed: sudo systemctl enable --now bluetooth
ASUS tools and GPU drivers must be installed for your specific hardware.
Review the NVIDIA environment variables and monitor names before logging in.
EOF
