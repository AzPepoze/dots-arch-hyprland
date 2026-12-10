[Back to README](../README.md)

# Options

Options come from three places:

| Place | Set by | Used by |
|-------|--------|---------|
| `config.json` | Configuration Editor, or by hand | Dotfile load and update |
| `update.sh` flags | Menu items, or the command line | Update |
| `load_configs.sh` flags | Menu items, or the command line | Dotfile load |

## config.json

Copy the example file first:

```bash
cp config.example.json config.json
```

> [!NOTE]
> `config.json` is in `.gitignore`. It stays on your machine and is not committed.

A missing key uses the default set in the script.

| Key | Example value | What it does |
|-----|---------------|--------------|
| `model` | `"pc"` | Loads `dots/<model>` after `dots/base`. Options: `laptop`, `pc`, `desktop`, or any folder in `dots/` except `base` and `post-install`. |
| `replace_end4_color_to_catpuccin` | `true` | Switches the QuickShell colors to Catppuccin. |
| `ensure_shell_link` | `true` | Links `~/.config/quickshell/shell` to `shell/` if missing. |
| `patch_hypr_shadow_render_power` | `true` | Sets Hyprland `render_power` to `4`, the largest value Hyprland accepts. |

Set `true` or `false` for the boolean keys. The only patch toggle is `patch_hypr_shadow_render_power`, which sets Hyprland `render_power` to `4`.

## update.sh

Run it from the menu or the command line:

```bash
bash update.sh [flags]
```

| Flag | What it does |
|------|--------------|
| `--auto` | Accepted. The script does not use it yet. |
| `--skip-vscode` | Skips the VS Code update. |
| Any other flag | Passed to `load_configs.sh`. See below. |

The menu uses these flags:

| Menu item | Flags |
|-----------|-------|
| Update system | `--skip-cursor --skip-gpu` |
| Update system, full | `--full` |

> [!WARNING]
> The update changes the system. It runs a full system upgrade with paru,
> updates Flatpak and global Bun packages, and loads your dotfiles.
> In normal mode it also cleans untracked files in the upstream dots-hyprland folder.

## load_configs.sh

Run it from the menu or the command line:

```bash
bash tools/load_configs.sh [flags]
```

| Flag | What it does |
|------|--------------|
| `--skip-gpu` | Does not ask to set up the GPU when `hypr/gpu.lua` is missing. |
| `--skip-cursor` | Does not ask to set up the cursor when `hypr/cursor.lua` is missing. |
| `--full` | Forced load. Also overwrites the preserved configs below. |
| `--force-config` | Overwrite preserved live configs even when they differ from the repo. |
| `--post` | Also loads `dots/post-install`. |

> [!NOTE]
> `~/.config/illogical-impulse/config.json` and `pinned.json` (topbar/sidebar widget config) are live state the shell edits in place. A normal load preserves them when they differ from the repo copy, keeping a backup in `~/.local/state/dots-config-backups/`. On first install the live file does not exist yet, so the repo copy is installed. `--force-config` (or `--full`) overwrites them.

Without flags, the script may ask about the GPU and cursor setup if those files are missing.
