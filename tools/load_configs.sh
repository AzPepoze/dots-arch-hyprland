#!/bin/bash
set -e

SOURCE=${BASH_SOURCE[0]}
while [ -L "$SOURCE" ]; do
	DIR=$( cd -P "$( dirname "$SOURCE" )" >/dev/null 2>&1 && pwd )
	SOURCE=$(readlink "$SOURCE")
	[[ $SOURCE != /* ]] && SOURCE=$DIR/$SOURCE
done
CURRENT_SCRIPT_DIR=$( cd -P "$( dirname "$SOURCE" )" >/dev/null 2>&1 && pwd )

source "$CURRENT_SCRIPT_DIR/../lib/init.sh"

# ============================
# Config
# ============================

CONFIGS_DIR_SYSTEM="$HOME"
EXTRA_LINKS=(
	"$REPO_DIR/ai/opencode-plugin|$HOME/.claude/skills/opencode"
	"$REPO_DIR/ai/opencode-plugin|$HOME/Project/claudecode-opencode-plugin"
)

source "$CURRENT_SCRIPT_DIR/utils/load_helpers.sh"
mapfile -t COPY_PATHS < <(get_config_list copy_paths)

# ============================
# Main logic
# ============================

load_configs_from_source() {
	local source_dir=$1
	local label_suffix=$2

	if [ ! -d "$source_dir" ]; then
		if [[ ! "$label_suffix" == *"custom"* ]]; then
			_log WARN "Configuration source directory not found at '$source_dir'. Skipping."
		fi
		return
	fi

	echo "============================================================"
	echo "Loading configurations from: $source_dir"
	echo "============================================================"

	for base_type_dir in "$source_dir"/*; do
		if [ ! -d "$base_type_dir" ]; then
			continue
		fi

		local base_type_name
		base_type_name=$(basename "$base_type_dir")

		local system_base_path=""
		case "$base_type_name" in
			"home")
				system_base_path="$HOME"
				;;
			"etc")
				system_base_path="/etc"
				;;
			*)
				_log WARN "Unknown base configuration type '$base_type_name'. Skipping."
				continue
				;;
		esac

		# Home folders are walked by sync_files; /etc keeps its recursive rsync + <add> find.
		local find_args=(-mindepth 1 -maxdepth 1)
		if [ "$base_type_name" == "etc" ]; then
			find_args=(-mindepth 1)
		fi

		find "$base_type_dir" "${find_args[@]}" -print0 | while IFS= read -r -d $'\0' item; do
			local relative_path="${item#$base_type_dir/}"
			local system_dest_path=""

			echo "$relative_path"

			if [ "$base_type_name" == "home" ]; then
				system_dest_path="$system_base_path/.$relative_path"
			elif [ "$base_type_name" == "etc" ]; then
				system_dest_path="$system_base_path/$relative_path"
			fi

			sync_files "$item" "$system_dest_path" "$(basename "$item")$label_suffix" ""
		done
	done
}

link_extra_repo_paths() {
	local pair src dest
	for pair in "${EXTRA_LINKS[@]}"; do
		src=${pair%%|*}
		dest=${pair#*|}
		if [ -e "$src" ]; then
			link_file "$src" "$dest"
		fi
	done
}

main() {
	if find "$REPO_DIR"/dots* -mindepth 2 -maxdepth 2 -type d -name etc 2>/dev/null | grep -q .; then
		sudo -v
	fi

	local skip_gpu=false
	local skip_cursor=false
	local FORCE_CONFIG=false
	local POST_INSTALL_MODE=false

	for arg in "$@"; do
		case $arg in
			--skip-gpu)
				skip_gpu=true
				;;
			--skip-cursor)
				skip_cursor=true
				;;
			--force-config)
				FORCE_CONFIG=true
				;;
			--post)
				POST_INSTALL_MODE=true
				;;
		esac
	done

	if [ "$skip_gpu" = false ]; then
		local gpu_lua_file="$HOME/.config/hypr/gpu.lua"
		if [ ! -f "$gpu_lua_file" ]; then
			echo -e "\n\e[1m[GPU Configurator]\e[0m Primary GPU configuration not found."
			read -p "Would you like to configure your GPU now? [y/N]: " configure_gpu_choice
			if [[ "$configure_gpu_choice" =~ ^[Yy]$ ]]; then
				"$CURRENT_SCRIPT_DIR/configs/gpu.sh"
			else
				_log INFO "Skipping GPU configuration (you can configure it anytime from Utilities menu)."
			fi
		else
			_log INFO "GPU already configured at '$gpu_lua_file'. Skipping auto-configuration."
		fi
	fi

	if [ "$skip_cursor" = false ]; then
		local cursor_lua_file="$HOME/.config/hypr/cursor.lua"
		if [ ! -f "$cursor_lua_file" ]; then
			echo -e "\n\e[1m[Cursor Configurator]\e[0m Cursor configuration not found."
			read -p "Would you like to configure your cursor theme now? [y/N]: " configure_cursor_choice
			if [[ "$configure_cursor_choice" =~ ^[Yy]$ ]]; then
				"$CURRENT_SCRIPT_DIR/configs/cursor.sh"
			else
				_log INFO "Skipping cursor configuration (you can configure it anytime from Utilities menu)."
			fi
		else
			_log INFO "Cursor already configured at '$cursor_lua_file'. Skipping auto-configuration."
		fi
	fi

	# Pipeline order: shell link -> apply configs.
	if [[ "$(get_config_bool 'ensure_shell_link' 'true')" == "true" ]]; then
		ensure_shell_link
	else
		_log INFO "Skipping QuickShell link based on config.json setting."
	fi

	if [[ "$(get_config_bool 'patch_hypr_shadow_render_power' 'true')" == "true" ]]; then
		patch_hypr_shadow_render_power
	else
		_log INFO "Skipping Hyprland shadow render_power patch based on config.json setting."
	fi

	local USER_MODEL
	USER_MODEL=$(get_user_model)
	_log INFO "User model detected: $USER_MODEL"

	# Topbar/sidebar (widget) config and the generated video-wallpaper
	# restore script are live state the shell edits in place.
	# Snapshot them before copying dots and restore after, unless forced.
	# First install has no live file, so the repo copy stands.
	local preserved_files=(".config/illogical-impulse/config.json" ".config/illogical-impulse/pinned.json" ".config/hypr/custom/scripts/__restore_video_wallpaper.sh")
	local preserve_snapshot=""
	local preserved_present=()
	if [ "$FORCE_CONFIG" = true ]; then
		_log INFO "Forced config load: live widget config will be overwritten."
	else
		preserve_snapshot=$(mktemp -d)
		local rel
		for rel in "${preserved_files[@]}"; do
			if [ -f "$HOME/$rel" ]; then
				mkdir -p "$preserve_snapshot/$(dirname "$rel")"
				cp "$HOME/$rel" "$preserve_snapshot/$rel"
				preserved_present+=("$rel")
			fi
		done
	fi

	if [ "$POST_INSTALL_MODE" = true ]; then
		load_configs_from_source "$REPO_DIR/dots/post-install" " (post-install)"
	fi

	load_configs_from_source "$REPO_DIR/dots/base" " (base)"

	if [ -n "$USER_MODEL" ]; then
		local MODEL_CONFIG_DIR="$REPO_DIR/dots/$USER_MODEL"
		if [ -d "$MODEL_CONFIG_DIR" ]; then
			load_configs_from_source "$MODEL_CONFIG_DIR" " ($USER_MODEL)"
		else
			_log WARN "Model-specific configuration directory '$MODEL_CONFIG_DIR' not found. Skipping."
		fi
	fi

	link_extra_repo_paths

	python3 "$REPO_DIR/tools/utils/godot_shortcuts.py" || _log WARN "Failed to set Godot shortcuts."

	if [ -n "$preserve_snapshot" ]; then
		local rel
		for rel in "${preserved_present[@]}"; do
			if ! cmp -s "$preserve_snapshot/$rel" "$HOME/$rel" 2>/dev/null; then
				mkdir -p "$DOTS_BACKUP_DIR/$(dirname "$rel")" "$HOME/$(dirname "$rel")"
				cp "$preserve_snapshot/$rel" "$DOTS_BACKUP_DIR/$rel"
				rm -f "$HOME/$rel"
				cp "$preserve_snapshot/$rel" "$HOME/$rel"
				_log INFO "Preserved live config '$rel' (repo copy differs; backup at '$DOTS_BACKUP_DIR/$rel'). Use --force-config to overwrite."
			fi
		done
		rm -rf "$preserve_snapshot"
	fi

	if [[ "$(get_config_bool 'replace_end4_color_to_catpuccin' 'true')" == "true" ]]; then
		merge_quickshell_colors
	else
		_log INFO "Skipping QuickShell color merge based on config.json setting."
	fi

	_log INFO "Reloading Hyprland configuration..."
	hyprctl reload 2>/dev/null || _log WARN "Hyprland is not running. Skipping reload."
	bash "$REPO_DIR/tools/utils/force_reload_quickshell.sh" || _log WARN "Failed to force reload QuickShell."

	echo "============================================================"
	_log SUCCESS "Configuration loading finished successfully."
	echo "============================================================"
}

# ============================
# Entry point
# ============================

main "$@"
