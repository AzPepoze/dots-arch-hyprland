#!/bin/bash

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../lib/init.sh"

#-------------------------------------------------------
# Group: Shell environment
#-------------------------------------------------------

# Creates the QuickShell Python venv from shell/requirements.txt.
install_shell_venv() {
    local venv="${XDG_STATE_HOME:-$HOME/.local/state}/quickshell/.venv"

    if [ -e "$venv/bin/python" ]; then
        _log INFO "QuickShell venv already exists. Skipping."
        return 0
    fi

    if ! command -v uv &>/dev/null; then
        install_pacman_package "uv" "uv"
    fi

    uv venv --prompt .venv "$venv" -p 3.12
    uv pip install --python "$venv/bin/python" -r "$REPO_DIR/shell/requirements.txt"
}

# Builds and installs MicroTeX from data/pkgbuilds/microtex with makepkg.
install_shell_microtex() {
    if [ -e /opt/MicroTeX/LaTeX ]; then
        _log INFO "MicroTeX already installed. Skipping."
        return 0
    fi

    local tmp
    tmp="$(mktemp -d)"
    trap 'rm -rf "$tmp"; trap - RETURN' RETURN

    cp "$REPO_DIR/data/pkgbuilds/microtex/PKGBUILD" "$tmp/"
    (cd "$tmp" && makepkg -si --noconfirm)
}

# Copies Google Sans Flex into the user font dir and refreshes the font cache.
install_shell_fonts() {
    local dest="${XDG_DATA_HOME:-$HOME/.local/share}/fonts/illogical-impulse-google-sans-flex"

    if [ -e "$dest" ]; then
        _log INFO "Google Sans Flex already installed. Skipping."
        return 0
    fi

    local tmp
    tmp="$(mktemp -d)"
    trap 'rm -rf "$tmp"; trap - RETURN' RETURN

    git clone --depth 1 https://github.com/end-4/google-sans-flex "$tmp"
    mkdir -p "$(dirname "$dest")"
    rsync -a --exclude .git "$tmp"/ "$dest"/
    fc-cache -f
}

# Adds the user to the hardware groups and enables the shell's services.
install_shell_groups_services() {
    sudo groupadd -f i2c
    sudo usermod -aG video,i2c,input "$(whoami)"
    echo i2c-dev | sudo tee /etc/modules-load.d/i2c-dev.conf >/dev/null

    if command -v systemctl &>/dev/null; then
        sudo systemctl enable --now bluetooth
    fi

    if ! systemctl --user enable --now ydotool; then
        _log WARN "Could not enable the ydotool user service. Skipping."
    fi
}

# Opens the Google sign-in window once, so the system center can sync Google Calendar and Tasks.
install_shell_google_account() {
    local accounts="$HOME/.config/goa-1.0/accounts.conf"
    if grep -qs "^Provider=google" "$accounts"; then
        _log INFO "A Google account is already connected. Skipping."
        return 0
    fi
    if ! command -v gnome-control-center &>/dev/null; then
        _log WARN "gnome-control-center is missing. Skipping the Google sign-in."
        return 0
    fi

    _log INFO "Sign in with Google, keep Calendar on, then close the window."
    # The window refuses to start outside GNOME unless it is told it runs there.
    XDG_CURRENT_DESKTOP=GNOME gnome-control-center online-accounts || true
    systemctl --user restart evolution-source-registry || _log WARN "Could not restart evolution-source-registry."
}

# Runs every shell environment step in order.
install_shell_env() {
    _log INFO "Setting up the QuickShell Python venv..."
    install_shell_venv

    _log INFO "Installing MicroTeX..."
    install_shell_microtex

    _log INFO "Installing Google Sans Flex..."
    install_shell_fonts

    _log INFO "Configuring groups and services..."
    install_shell_groups_services

    _log INFO "Connecting Google Calendar and Tasks..."
    install_shell_google_account

    _log SUCCESS "Shell environment setup finished."
}
