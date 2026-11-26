#!/bin/bash

get_user_model() {
	if [ ! -f "$CONFIG_FILE" ]; then
		_log WARN "$CONFIG_FILE not found. Defaulting to 'pc'." >&2
		echo "pc"
		return
	fi

	if ! command -v jq &> /dev/null; then
		_log WARN "'jq' command not found. Defaulting to 'pc'." >&2
		echo "pc"
		return
	fi

	local model
	model=$(jq -r '.model' "$CONFIG_FILE")
	if [ "$model" == "null" ] || [ -z "$model" ]; then
		_log WARN "Model not found in $CONFIG_FILE. Defaulting to 'pc'." >&2
		echo "pc"
	else
		echo "$model"
	fi
}

append_config_content() {
	local source_file=$1
	local dest_file=$2
	local config_name=$3

	_log INFO "Appending content from '$source_file' to '$dest_file'."

	if [ ! -f "$source_file" ]; then
		_log WARN "Source file for appending not found at '$source_file'. Skipping."
		return
	fi

	local use_sudo=""
	if [[ "$dest_file" == "/etc"* ]]; then
		use_sudo="sudo"
		_log INFO "Using sudo for operations in $dest_file"
	fi

	if [ ! -f "$dest_file" ]; then
		_log INFO "Destination file '$dest_file' does not exist. Creating it."
		$use_sudo touch "$dest_file"
	fi

	local first_line
	first_line=$(grep -m1 . "$source_file")
	if [ -f "$dest_file" ] && grep -qxF -- "$first_line" "$dest_file"; then
		_log INFO "'$dest_file' already has this content. Skipping append."
		return
	fi

	if $use_sudo tee -a "$dest_file" < "$source_file" > /dev/null; then
		_log SUCCESS "Successfully appended content to '$dest_file'."
	else
		_log ERROR "Failed to append content to '$dest_file'."
	fi
}

sync_files() {
	local source_path=$1
	local dest_path=$2
	local config_name=$3
	local exclude_path=$4

	echo "--- Loading '$config_name' ---"
	if [ ! -e "$source_path" ]; then
		_log WARN "Source path for '$config_name' not found at '$source_path'. Skipping."
		return
	fi

	local use_sudo=""
	if [[ "$dest_path" == "/etc"* ]]; then
		use_sudo="sudo"
		_log INFO "Using sudo for operations in $dest_path"
	fi

	if [ -d "$source_path" ]; then
		$use_sudo mkdir -p "$dest_path"

		local rsync_args=("-av")
		if [ -n "$exclude_path" ]; then
			rsync_args+=("--exclude=$exclude_path")
		fi
		rsync_args+=("--exclude=*<add>*")

		$use_sudo rsync "${rsync_args[@]}" "$source_path/" "$dest_path/"
	elif [ -f "$source_path" ]; then
		if [[ "$source_path" == *"<add>"* ]]; then
			local actual_dest_file="${dest_path/<add>/}"
			append_config_content "$source_path" "$actual_dest_file" "$config_name"
		else
			$use_sudo mkdir -p "$(dirname "$dest_path")"
			$use_sudo cp "$source_path" "$dest_path"
		fi
	fi
	echo "---------------------------"
}

merge_quickshell_colors() {
	echo "--- Merging QuickShell colors.json ---"

	if ! command -v jq &> /dev/null; then
		_log WARN "'jq' command not found. Cannot merge colors.json. Skipping."
		return
	fi

	local repo_colors_file="$REPO_DIR/dots/end4_catppuccin_theme.json"
	local system_colors_file="$CONFIGS_DIR_SYSTEM/.local/state/quickshell/user/generated/colors.json"

	if [ ! -f "$repo_colors_file" ]; then
		repo_colors_file="$REPO_DIR/dots/base/home/local/state/quickshell/user/generated/colors.json"
		_log WARN "Catppuccin theme file not found, falling back to default repo colors.json"
		if [ ! -f "$repo_colors_file" ]; then
			_log WARN "Repo colors.json not found. Skipping."
			return
		fi
	fi

	mkdir -p "$(dirname "$system_colors_file")"

	if [ ! -f "$system_colors_file" ]; then
		_log INFO "No existing colors.json found. Copying from repo."
		if jq -e 'type == "array"' "$repo_colors_file" > /dev/null; then
			jq '.[0]' "$repo_colors_file" > "$system_colors_file"
		else
			cp "$repo_colors_file" "$system_colors_file"
		fi
		echo "------------------------------------"
		return
	fi

	_log INFO "Existing colors.json found. Merging with repo version."

	if jq -e 'type == "array"' "$system_colors_file" > /dev/null; then
		_log WARN "System colors.json is an array. Fixing by extracting first element."
		local fixed_temp
		fixed_temp=$(mktemp)
		if jq '.[0]' "$system_colors_file" > "$fixed_temp"; then
			mv "$fixed_temp" "$system_colors_file"
		else
			_log ERROR "Failed to fix system colors.json. Skipping merge."
			rm -f "$fixed_temp"
			return
		fi
	fi

	local temp_file
	temp_file=$(mktemp)

	if jq -e 'type == "array"' "$repo_colors_file" > /dev/null; then
		jq -s '.[0] * .[1][0]' "$system_colors_file" "$repo_colors_file" > "$temp_file"
	else
		jq -s '.[0] * .[1]' "$system_colors_file" "$repo_colors_file" > "$temp_file"
	fi

	if [ $? -eq 0 ] && [ -s "$temp_file" ]; then
		mv "$temp_file" "$system_colors_file"
		_log SUCCESS "Successfully merged colors.json."
	else
		_log ERROR "Failed to merge colors.json."
		rm -f "$temp_file"
	fi
	echo "------------------------------------"
}

patch_hypr_shadow_render_power() {
	echo "--- Patching Hyprland shadow render_power (max is 4) ---"
	# Upstream ships 10, which makes Hyprland throw on load and skip the
	# rest of the config. The file is upstream-owned, so re-apply on every run.
	local hypr_general="$HOME/.config/hypr/hyprland/general.lua"
	if [ ! -f "$hypr_general" ]; then
		_log WARN "Hyprland general.lua not found at '$hypr_general'. Skipping."
	elif grep -q 'render_power = 10,' "$hypr_general"; then
		sed -i 's/render_power = 10,/render_power = 4,/' "$hypr_general"
		_log SUCCESS "Set shadow render_power to 4."
	else
		_log INFO "Shadow render_power already valid. Skipping."
	fi
	echo "------------------------------------"
}

ensure_shell_link() {
	echo "--- Ensuring QuickShell link ---"
	local shell_dir="$HOME/.config/quickshell/shell"

	if [ -L "$shell_dir" ] && [ "$(readlink -f "$shell_dir")" == "$(readlink -f "$SHELL_DIR")" ]; then
		_log INFO "QuickShell shell is linked to the repo."
	elif [ ! -e "$shell_dir" ]; then
		mkdir -p "$(dirname "$shell_dir")"
		ln -s "$SHELL_DIR" "$shell_dir"
		_log SUCCESS "Linked $shell_dir to the repo copy."
	else
		_log WARN "$shell_dir exists and is not our link. Move it aside, then re-run. Skipping."
	fi
	echo "------------------------------------"
}

get_config_bool() {
	local key=$1
	local default_value=$2

	if [ ! -f "$CONFIG_FILE" ]; then
		_log WARN "$CONFIG_FILE not found. Defaulting to '$default_value'." >&2
		echo "$default_value"
		return
	fi

	if ! command -v jq &> /dev/null; then
		_log WARN "'jq' command not found. Defaulting to '$default_value'." >&2
		echo "$default_value"
		return
	fi

	local value
	value=$(jq -r --arg key "$key" '.[$key]' "$CONFIG_FILE")
	if [ "$value" == "null" ] || [ -z "$value" ]; then
		_log WARN "Key '$key' not found in $CONFIG_FILE. Defaulting to '$default_value'." >&2
		echo "$default_value"
	else
		echo "$value"
	fi
}

disable_shell_overrides() {
	echo "--- Disabling shell Hyprland overrides ---"
	local hyprland_lua="$HOME/.config/hypr/hyprland.lua"
	if [ ! -f "$hyprland_lua" ]; then
		_log WARN "hyprland.lua not found. Skipping."
		return
	fi
	# dots-hyprland updates re-enable this require; the shell must stay out
	# of Hyprland settings (custom/general.lua owns kb_layout, blur, ...).
	if grep -q '^require("hyprland.shellOverrides.main")' "$hyprland_lua"; then
		sed -i 's#^require("hyprland.shellOverrides.main")#-- require("hyprland.shellOverrides.main") -- disabled: shell must not override Hyprland settings#' "$hyprland_lua"
		_log SUCCESS "Shell overrides disabled."
	else
		_log INFO "Shell overrides already disabled. Skipping."
	fi
	echo "------------------------------------"
}
