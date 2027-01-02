[Back to README](../README.md)

# Layout

| Folder or file | What it holds |
|----------------|---------------|
| `main.sh` | Entry point. Builds and starts the menu. |
| `update.sh` | Updates packages, then loads dotfiles. See [options](options.md). |
| `config.example.json` | Template for `config.json`. |
| `lib/` | Shared bash helpers. `lib/init.sh` loads them all. |
| `install/` | Numbered install modules, `01` to `08`. `08-shell-env.sh` sets up the shell's Python venv, MicroTeX, groups and fonts. |
| `tools/` | Menu scripts and helpers. |
| `tools/configs/` | Interactive setup: cursor, GPU, auto login, Wi-Fi. |
| `tools/utils/` | Maintenance helpers: cleanup, mirrors, QuickShell reset. |
| `tools/load_configs.sh` | Links dotfiles into place. Files in `copy_paths` are copied instead. |
| `data/godot/shortcuts.json` | Godot editor shortcuts, written by `tools/utils/godot_shortcuts.py` when configs load. Godot must be closed. |
| `tools/update_end4.sh` | Lists new upstream commits. Changes nothing. See [end4 sources](end4.md). |
| `hypr/` | Hyprland startup script and keybind files. |
| `shell/` | The QuickShell UI (shell name `shell`). Linked to `~/.config/quickshell/shell`. Two upstream sources: pctrade (primary) and end-4 `quickshell/ii` (files `shell/` lacks). See [end4 sources](end4.md). |
| `upstream/` | `UPSTREAM.json`: the pinned end-4 and end4-pC commits and the path map. See [end4 sources](end4.md). |
| `data/` | Assets: cowsay, cursors, images and package lists. |
| `data/packages/` | Package lists per machine type. See [packages](../data/packages/README.md). |
| `data/packages/end4/` | Package lists for the shell. |
| `data/pkgbuilds/` | Package build files, such as `microtex`. |
| `dots/base/` | Dotfiles that every machine gets. `dots/base/home/` holds all dotfiles, including end-4's non-shell configs. Each top folder maps to `~/.<name>/`: `config/` to `~/.config/`, `claude/` to `~/.claude/`. |
| `dots/base/home/local/bin/git-look` | One-call git state (fetch, branch, changed files, skipped files, diff). Linked to `~/.local/bin/`. Run `git-look -h`. |
| `dots/base/home/local/bin/claude-usage` | Shows what used Claude Code tokens from local logs: cost, who, top chats, fill estimate and limits hit. Run `claude-usage -h`. |
| `dots/base/home/config/REAPER/` | REAPER menu colors and the theme script. Run `python3 ~/.config/REAPER/Scripts/fl-catppuccin/build_theme.py` (needs `python-numpy` and `python-pillow`) to build the `FL_Catppuccin` theme from the stock one. |
| `dots/<model>/` | Dotfiles for one machine type, such as `pc`. |
| `tui/` | Go source for the menu app. `tui/cmd/dots` is the entry point. |
| `docs/` | These pages. |
