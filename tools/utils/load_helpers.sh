#!/bin/bash

# ============================
# Config
# ============================

: "${DOTS_BACKUP_DIR:=$HOME/.local/state/dots-config-backups/$(date +%Y%m%d-%H%M%S)}"

# ============================
# Helpers
# ============================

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

link_file() {
	local src=$1
	local dest=$2
	local src_abs
	src_abs=$(readlink -f "$src")

	if [ -L "$dest" ] && [ "$(readlink -f "$dest")" == "$src_abs" ]; then
		_log INFO "'$dest' already links to the repo."
		return
	fi

	if [ -e "$dest" ] || [ -L "$dest" ]; then
		local backup="$DOTS_BACKUP_DIR/${dest#$HOME/}"
		mkdir -p "$(dirname "$backup")"
		mv "$dest" "$backup"
		_log WARN "Backed up '$dest' to '$backup'."
	fi

	mkdir -p "$(dirname "$dest")"
	ln -sfn "$src_abs" "$dest"
	_log SUCCESS "Linked '$dest' to '$src_abs'."
}

is_copy_path() {
	local rel="${1#$HOME/}"
	local path
	for path in "${COPY_PATHS[@]}"; do
		[[ "$path" == "$rel" ]] && return 0
	done
	return 1
}

is_merge_target() {
	local src=$1
	local name
	name=$(basename "$src")
	local sibling
	while IFS= read -r -d '' sibling; do
		[[ "$(basename "${sibling/<add>/}")" == "$name" ]] && return 0
	done < <(find "$(dirname "$src")" -maxdepth 1 -name '*<add>*' -print0)
	return 1
}

is_linked_home_file() {
	local src=$1
	local dest=$2
	[[ "$dest" == "$HOME/"* ]] || return 1
	is_copy_path "$dest" && return 1
	is_merge_target "$src" && return 1
	return 0
}

copy_file() {
	local src=$1
	local dest=$2
	local use_sudo=""
	if [[ "$dest" == "/etc"* ]]; then
		use_sudo="sudo"
	fi

	$use_sudo mkdir -p "$(dirname "$dest")"
	if [ -L "$dest" ]; then
		$use_sudo rm -f "$dest"
	fi
	$use_sudo cp "$src" "$dest"
}

sync_one_file() {
	local source_file=$1
	local dest_file=$2
	local config_name=$3

	if [[ "$source_file" == *"<add>"* ]]; then
		local actual_dest_file="${dest_file/<add>/}"
		append_config_content "$source_file" "$actual_dest_file" "$config_name"
	elif is_linked_home_file "$source_file" "$dest_file"; then
		link_file "$source_file" "$dest_file"
	elif is_copy_path "$dest_file" && [ -f "$dest_file" ] && [ ! -L "$dest_file" ] && [ "$FORCE_CONFIG" != true ]; then
		_log INFO "Keeping live '$dest_file' (copy_paths; use --force-config to reset)."
	else
		copy_file "$source_file" "$dest_file"
	fi
}

sync_home_dir() {
	local source_path=$1
	local dest_path=$2
	local config_name=$3
	local source_file

	while IFS= read -r -d '' source_file; do
		sync_one_file "$source_file" "$dest_path/${source_file#$source_path/}" "$config_name"
	done < <(find "$source_path" -type f ! -name '*<add>*' -print0)
	while IFS= read -r -d '' source_file; do
		sync_one_file "$source_file" "$dest_path/${source_file#$source_path/}" "$config_name"
	done < <(find "$source_path" -type f -name '*<add>*' -print0)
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

	if [ -d "$source_path" ] && [[ "$dest_path" == "$HOME/"* ]]; then
		sync_home_dir "$source_path" "$dest_path" "$config_name"
	elif [ -d "$source_path" ]; then
		$use_sudo mkdir -p "$dest_path"

		local rsync_args=("-av")
		if [ -n "$exclude_path" ]; then
			rsync_args+=("--exclude=$exclude_path")
		fi
		rsync_args+=("--exclude=*<add>*")

		$use_sudo rsync "${rsync_args[@]}" "$source_path/" "$dest_path/"
	elif [ -f "$source_path" ]; then
		sync_one_file "$source_path" "$dest_path" "$config_name"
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
	link_file "$SHELL_DIR" "$HOME/.config/quickshell/shell"
	echo "------------------------------------"
}

get_config_list() {
	local key=$1

	if [ ! -f "$CONFIG_FILE" ] || ! command -v jq &> /dev/null; then
		return
	fi

	local example_file="$REPO_DIR/config.example.json"
	if jq -e --arg key "$key" 'has($key)' "$CONFIG_FILE" > /dev/null || [ ! -f "$example_file" ]; then
		jq -r --arg key "$key" '.[$key] // [] | .[]' "$CONFIG_FILE"
	else
		jq -r --arg key "$key" '.[$key] // [] | .[]' "$example_file"
	fi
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

