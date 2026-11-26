[Back to README](../README.md)

# Layout

| Folder or file | What it holds |
|----------------|---------------|
| `main.sh` | Entry point. Builds and starts the menu. |
| `update.sh` | Updates packages, then loads dotfiles. See [options](options.md). |
| `config.example.json` | Template for `config.json`. |
| `lib/` | Shared bash helpers. `lib/init.sh` loads them all. |
| `install/` | Numbered install modules, `01` to `07`. |
| `tools/` | Menu scripts and helpers. |
| `tools/configs/` | Interactive setup: cursor, GPU, auto login, Wi-Fi. |
| `tools/utils/` | Maintenance helpers: cleanup, mirrors, QuickShell reset. |
| `tools/load_configs.sh` | Copies dotfiles into place. |
| `hypr/` | Hyprland startup script and keybind files. |
| `end4/` | The end-4 dots (`dots-hyprland/`) and the end4-pC shell (`end4-pC/`), with their upstream history. |
| `data/` | Assets: cowsay, cursors, images and package lists. |
| `data/packages/` | Package lists per machine type. See [packages](../data/packages/README.md). |
| `dots/base/` | Dotfiles that every machine gets. |
| `dots/<model>/` | Dotfiles for one machine type, such as `pc`. |
| `tui/` | Go source for the menu app. `tui/cmd/dots` is the entry point. |
| `docs/` | These pages. |
