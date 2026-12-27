#!/bin/bash
#----------------------------------------------------------------------
# Cursor Configurator
#
# Installs and configures cursor themes for Hyprland.
#----------------------------------------------------------------------

set -e

#-------------------------------------------------------
# Environment & Setup
#-------------------------------------------------------
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"
source "$SCRIPT_DIR/../../lib/init.sh"
CONFIGS_DIR_SYSTEM="$HOME"
SECONDS=0

#-------------------------------------------------------
# Helper Functions
#-------------------------------------------------------
# Usage: _set_ini_key FILE KEY VALUE   (replace "KEY=..." or append under [Settings])
_set_ini_key() {
    local file=$1 key=$2 value=$3
    if grep -q "^$key=" "$file"; then
        sed -i "s|^$key=.*|$key=$value|" "$file"
    else
        printf '%s=%s\n' "$key" "$value" >> "$file"
    fi
}

# Usage: _set_xres_key KEY VALUE   (replace "KEY: ..." or append in ~/.Xresources)
_set_xres_key() {
    local file="$CONFIGS_DIR_SYSTEM/.Xresources" key=$1 value=$2
    touch "$file"
    if grep -q "^$key:" "$file"; then
        sed -i "s|^$key:.*|$key: $value|" "$file"
    else
        printf '%s: %s\n' "$key" "$value" >> "$file"
    fi
}

# X11/XWayland, Wine and GTK fall back to these when they ignore XCURSOR_*
_write_legacy_cursor_sinks() {
    local theme=$1 size=$2
    local default_dir="$CONFIGS_DIR_SYSTEM/.icons/default"
    mkdir -p "$default_dir"
    printf '[Icon Theme]\nName=Default\nInherits=%s\n' "$theme" > "$default_dir/index.theme"

    local gtk_ini
    for gtk_ini in "$CONFIGS_DIR_SYSTEM/.config/gtk-3.0/settings.ini" "$CONFIGS_DIR_SYSTEM/.config/gtk-4.0/settings.ini"; do
        [ -f "$gtk_ini" ] || continue
        _set_ini_key "$gtk_ini" gtk-cursor-theme-name "$theme"
        _set_ini_key "$gtk_ini" gtk-cursor-theme-size "$size"
    done

    _set_xres_key Xcursor.theme "$theme"
    _set_xres_key Xcursor.size "$size"
    if command -v xrdb &> /dev/null && [ -n "$DISPLAY" ]; then
        xrdb -merge "$CONFIGS_DIR_SYSTEM/.Xresources" || _log WARN "xrdb merge failed"
    fi

    if command -v kwriteconfig6 &> /dev/null; then
        kwriteconfig6 --file kcminputrc --group Mouse --key cursorTheme "$theme"
        kwriteconfig6 --file kcminputrc --group Mouse --key cursorSize "$size"
    fi
}

update_cursor_conf() {
    local theme=$1
    local size=$2

    local cursor_lua_file="$CONFIGS_DIR_SYSTEM/.config/hypr/cursor.lua"
    local legacy_cursor_conf="$CONFIGS_DIR_SYSTEM/.config/hypr/cursor.conf"
    mkdir -p "$(dirname "$cursor_lua_file")"

    # Clean up legacy configuration file if present
    rm -f "$legacy_cursor_conf"

    if [ -z "$theme" ]; then
        _log INFO "No cursor theme provided. Creating blank cursor.lua."
        cat /dev/null > "$cursor_lua_file"
        _log SUCCESS "Successfully created blank '$cursor_lua_file'."
        return
    fi

    _log INFO "Updating cursor configuration..."

    # Generate custom Lua configuration file
    cat > "$cursor_lua_file" <<- EOL
-- Cursor settings managed by config-loader
hl.env("XCURSOR_THEME", "$theme")
hl.env("XCURSOR_SIZE", "$size")
hl.env("HYPRCURSOR_THEME", "$theme")
hl.env("HYPRCURSOR_SIZE", "$size")
EOL

    # Apply GTK cursor preferences
    if command -v gsettings &> /dev/null; then
        _log INFO "Setting GTK cursor theme and size..."
        gsettings set org.gnome.desktop.interface cursor-theme "$theme"
        gsettings set org.gnome.desktop.interface cursor-size "$size"
    fi

    _write_legacy_cursor_sinks "$theme" "$size"

    # Allow Flatpaks to read local icons
    if command -v flatpak &> /dev/null; then
        _log INFO "Applying Flatpak cursor overrides..."
        flatpak override --filesystem=~/.icons:ro --user || true
    fi

    # Apply cursor immediately via hyprctl if running under Hyprland
    if command -v hyprctl &> /dev/null && [ -n "$HYPRLAND_INSTANCE_SIGNATURE" ]; then
        _log INFO "Applying cursor live via hyprctl..."
        hyprctl setcursor "$theme" "$size" || _log WARN "hyprctl setcursor failed"
    fi

    _log SUCCESS "Successfully generated '$cursor_lua_file' and applied system settings for theme '$theme' with size $size."
}

# Usage: _extract_cursor CURSOR_FILE OUT_DIR   (writes PNGs and OUT_DIR/conf)
_extract_cursor() {
    local file=$1
    local dir=$2

    mkdir -p "$dir"
    xcur2png -q -d "$dir" -c "$dir/conf" "$file" >/dev/null
}

# Usage: _cursor_sizes CONF_FILE   (prints unique sizes, ascending)
_cursor_sizes() {
    awk '!/^#/ && NF {print $1}' "$1" | sort -un
}

# Usage: _ensure_cursor_tools   (installs xcur2png, xcursorgen, magick if missing)
_ensure_cursor_tools() {
    local pair cmd pkg

    for pair in xcur2png:xcur2png xcursorgen:xorg-xcursorgen magick:imagemagick; do
        cmd=${pair%%:*}
        pkg=${pair#*:}
        if ! command -v "$cmd" &>/dev/null; then
            install_pacman_package "$pkg" "$pkg"
        fi
    done
}

# Usage: _add_cursor_size CURSOR_FILE SIZE BASE
# Adds SIZE frames, scaled from the BASE frames, and rebuilds CURSOR_FILE.
_add_cursor_size() {
    local file=$1
    local size=$2
    local base=$3
    local dir="$_cursor_work_dir/$(basename "$file")"
    local conf="$dir/conf"
    local pct=$(( size * 100 / base ))
    local base_lines added="" s xhot yhot png delay name new_png

    _extract_cursor "$file" "$dir"
    base_lines=$(awk '!/^#/ && NF' "$conf")

    while read -r s xhot yhot png delay; do
        [ "$s" = "$base" ] || continue
        name=$(basename "$png")
        new_png="${name%.png}_${size}.png"
        magick "$dir/$name" -filter Lanczos -resize "${pct}%" "$dir/$new_png"
        added+="$size $(( xhot * size / base )) $(( yhot * size / base )) $new_png $delay"$'\n'
    done <<< "$base_lines"

    printf '%s\n%s' "$base_lines" "$added" > "$conf"
    (cd "$dir" && xcursorgen conf "$file")
}

# Usage: ensure_cursor_size THEME_DIR SIZE
ensure_cursor_size() {
    local theme_dir=$1
    local size=$2
    local cursors_dir="$theme_dir/cursors"
    local sizes base file

    _cursor_work_dir=$(mktemp -d)
    trap 'rm -rf "$_cursor_work_dir"' EXIT

    _extract_cursor "$cursors_dir/left_ptr" "$_cursor_work_dir/probe"
    sizes=$(_cursor_sizes "$_cursor_work_dir/probe/conf")
    if grep -qx -- "$size" <<< "$sizes"; then
        return 0
    fi

    _log INFO "Theme has no ${size}px images, building them..."
    _ensure_cursor_tools

    base=$(tail -n 1 <<< "$sizes")
    while IFS= read -r file; do
        _add_cursor_size "$file" "$size" "$base"
    done < <(find "$cursors_dir" -mindepth 1 -maxdepth 1 -type f)

    _log SUCCESS "Built ${size}px cursor images for '$(basename "$theme_dir")'."
}

# Prints theme names from the built dir and from the user icon dir (dirs with cursors/).
_list_cursor_themes() {
    local dir

    {
        find "$BUILT_THEMES_DIR" -maxdepth 1 -mindepth 1 -type d -exec basename {} \; 2>/dev/null
        for dir in "$USER_ICON_DIR"/*/; do
            if [ -d "$dir/cursors" ]; then
                basename "$dir"
            fi
        done
    } | sort -u
}

configure_cursor_theme() {
    # All status messages are redirected to stderr (>&2) to avoid being captured by command substitution.
    echo "" >&2
    echo "Starting Cursor Theme Installation..." >&2

    mapfile -t themes < <(_list_cursor_themes)
    if [ ${#themes[@]} -eq 0 ]; then
        _log ERROR "No cursor themes found in '$BUILT_THEMES_DIR' or '$USER_ICON_DIR'."
        echo "Please run the 'tools/utils/build_cursors.sh' script from the project root first." >&2
        return 1
    fi

    themes+=("None")
    themes+=("Exit")

    echo "Select the cursor theme to install:" >&2
    select theme_name in "${themes[@]}"; do
        case "$theme_name" in
            "None")
                echo "No cursor theme selected. Creating blank configuration." >&2
                echo "" # Return empty string to main
                return 0
                ;;
            "Exit")
                echo "Exiting without installation." >&2
                return 1
                ;;
            *)
                if [[ " ${themes[*]} " =~ " ${theme_name} " ]]; then
                    echo "Installing theme: $theme_name" >&2

                    # An installed theme may have more sizes than the built one, so never copy over it
                    if [ -d "$BUILT_THEMES_DIR/$theme_name" ] && [ ! -d "$USER_ICON_DIR/$theme_name" ]; then
                        mkdir -p "$USER_ICON_DIR"
                        echo "Ensured icon directory exists at '$USER_ICON_DIR'" >&2

                        cp -r "$BUILT_THEMES_DIR/$theme_name" "$USER_ICON_DIR/"

                        # Redirect log output to stderr to keep stdout reserved for the return value
                        _log SUCCESS "Copied '$theme_name' to '$USER_ICON_DIR'" >&2
                    fi

                    # Return the selected theme name to the caller via stdout
                    echo "$theme_name"
                    break
                else
                    _log ERROR "Invalid option '$REPLY'. Please try again."
                fi
                ;;
        esac
    done
}

#-------------------------------------------------------
# Cursor Size Selector
#-------------------------------------------------------
# Usage: _read_custom_cursor_size   (re-asks until a positive integer is given)
_read_custom_cursor_size() {
    local input

    while true; do
        read -r -p "Enter cursor size in pixels: " input
        if [[ "$input" =~ ^[1-9][0-9]*$ ]]; then
            echo "$input"
            return 0
        fi
        _log ERROR "'$input' is not a positive integer. Try again."
    done
}

configure_cursor_size() {
    local sizes=("24" "32" "40" "48" "64" "Custom")
    local default_size=32

    echo "" >&2
    echo "Select cursor size (bigger = easier to see):" >&2
    select size in "${sizes[@]}"; do
        case "$size" in
            "Custom")
                _read_custom_cursor_size
                return 0
                ;;
            "")
                echo "Invalid option. Using default ($default_size)." >&2
                echo "$default_size"
                return 0
                ;;
            *)
                echo "$size"
                return 0
                ;;
        esac
    done
}

#-------------------------------------------------------
# Main Logic
#-------------------------------------------------------
main() {
    local selected_cursor_theme
    selected_cursor_theme=$(configure_cursor_theme)

    local configure_status=$?

    if [ "$configure_status" -eq 0 ]; then
        local selected_size
        selected_size=$(configure_cursor_size)
        if [ -n "$selected_cursor_theme" ]; then
            ensure_cursor_size "$USER_ICON_DIR/$selected_cursor_theme" "$selected_size"
        fi
        update_cursor_conf "$selected_cursor_theme" "$selected_size"
    else
        _log INFO "Cursor configuration was exited. No changes made."
    fi
}

#-------------------------------------------------------
# Script Execution
#-------------------------------------------------------
main "$@"
_log INFO "Finished in ${SECONDS}s."
