#!/bin/bash
# Entry point for every script. Source this file first:
#   source "<path to>/lib/init.sh"
# It sets REPO_DIR and loads the shared helpers.

_LIB_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

export REPO_DIR
REPO_DIR="$(dirname "$_LIB_DIR")"
export CONFIG_FILE="$REPO_DIR/config.json"
export END4_DIR="$REPO_DIR/end4/dots-hyprland"
export END4_PC_DIR="$REPO_DIR/end4/end4-pC"
export BUILT_THEMES_DIR="$REPO_DIR/data/cursors"
export USER_ICON_DIR="$HOME/.local/share/icons"

source "$_LIB_DIR/log.sh"
source "$_LIB_DIR/prompt.sh"
source "$_LIB_DIR/pkg.sh"
