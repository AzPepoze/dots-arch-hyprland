#!/bin/bash
# Package install helpers for pacman, paru (AUR) and flatpak.

# Removes stale node-gyp files that block pacman installs.
resolve_pacman_file_conflicts() {
    local node_gyp_dir="/usr/lib/node_modules/node-gyp/node_modules"
    local stale_file="$node_gyp_dir/isexe/LICENSE.md"

    if [ -f "$stale_file" ] && ! pacman -Qo "$stale_file" &>/dev/null; then
        _log INFO "Detecting untracked node-gyp files. Cleaning up..."
        sudo rm -rf "$node_gyp_dir"
    fi
}

# Usage: install_pacman_package PACKAGE FRIENDLY_NAME
install_pacman_package() {
    local package="$1"
    local friendly_name="$2"

    resolve_pacman_file_conflicts
    echo "Installing $friendly_name..."
    sudo pacman -S --needed "$package" --noconfirm
    echo "$friendly_name installation completed successfully."
}

# Usage: install_paru_package PACKAGE FRIENDLY_NAME [noconfirm=true|false]
install_paru_package() {
    local package="$1"
    local friendly_name="$2"
    local noconfirm="${3:-true}"

    resolve_pacman_file_conflicts

    if ! command -v paru &>/dev/null; then
        _log ERROR "paru is not installed. Skipping $friendly_name installation."
        return 1
    fi

    echo "Installing $friendly_name ($package) using paru..."

    local paru_args=(-S --needed)
    [ "$noconfirm" = "true" ] && paru_args+=(--noconfirm)

    if paru "${paru_args[@]}" "$package"; then
        _log SUCCESS "$friendly_name installation completed successfully."
        return 0
    fi

    _log ERROR "$friendly_name installation failed."
    return 1
}

# Installs flatpak if it is missing.
check_flatpak() {
    if ! command -v flatpak &>/dev/null; then
        _log INFO "Flatpak is not installed. Installing Flatpak..."
        install_pacman_package "flatpak" "Flatpak"
    fi
}

# Usage: install_flatpak_package APP_ID FRIENDLY_NAME
install_flatpak_package() {
    local package_id="$1"
    local friendly_name="$2"

    check_flatpak
    echo "Installing $friendly_name from Flathub..."
    flatpak install flathub "$package_id" -y
    echo "$friendly_name installation completed."
}

# Installs jq if it is missing.
install_jq() {
    if ! command -v jq &>/dev/null; then
        echo "jq not found. Installing..."
        install_pacman_package "jq" "jq"
    fi
}

# Deletes the makepkg build trees inside the end-4 dots folder (about 2.5 GB).
# The packages are already installed, so the trees are only build leftovers.
clean_end4_build() {
    local src_dir="$END4_DIR/sdata/dist-arch"
    if [ ! -d "$src_dir" ]; then
        _log WARN "end-4 dots not found at '$END4_DIR'. Skipping build cleanup."
        return 0
    fi
    find "$src_dir" -mindepth 2 -maxdepth 2 -type d -name src -exec rm -rf {} +
    _log SUCCESS "Removed end-4 build trees."
}
