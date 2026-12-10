# Az Arch Hyprland Dotfiles

Personal dotfiles for Arch Linux with the Hyprland window manager. The configs
start from [end-4's dotfiles](https://github.com/end-4/dots-hyprland) and add
packages, system tweaks, a QuickShell UI and a terminal menu (TUI) that runs everything.

> [!NOTE]
> Terms used here:
>
> | Term | Meaning |
> |------|---------|
> | Dotfiles | Config files in your home folder, such as `~/.config/...` |
> | AUR | Arch User Repository, community package builds |
> | Flatpak | Sandboxed app packages |
> | TUI | Text user interface, a menu you use in the terminal |

## Features

-   Automated setup of the dotfiles, apps, command-line tools, the QuickShell UI and system services.
-   Helper scripts for managing the system, keybinds and file syncing.
-   Custom cursor.

## Quick start

1. Clone the repo into your home folder:

   ```bash
   cd ~
   git clone https://github.com/AzPepoze/dots-arch-hyprland.git
   cd ~/dots-arch-hyprland
   ```

2. Create your config file from the example. See [options](docs/options.md).

   ```bash
   cp config.example.json config.json
   ```

3. Start the TUI menu. See [TUI](docs/tui.md).

   ```bash
   bash main.sh
   ```

4. Open **Setup**, then **Install packages** for a first-time setup. See [install](docs/install.md).

5. Later, open **Maintain**, then **Update system** to update. See [update](docs/options.md#updatesh).

## More

| Topic | What it covers |
|-------|----------------|
| [Install](docs/install.md) | What the installer does, step by step |
| [TUI](docs/tui.md) | Start commands, screens, keys and colors |
| [Build](docs/build.md) | How the menu app is built |
| [Options](docs/options.md) | `config.json` keys and script flags |
| [Layout](docs/layout.md) | What each folder holds |
| [Development](docs/development.md) | How to add a menu entry, helper or install module |
| [Quickshell](docs/quickshell.md) | The default shell, its settings and patch toggle |
| [end4 sources](docs/end4.md) | The pinned upstreams and how to update them |
| [Customization](docs/customization.md) | Override any dotfile with `dots-custom` |
| [Laptop](docs/laptop.md) | Suspend, lid handling, power profiles and Wi-Fi fix |
| [Package profiles](data/packages/README.md) | Package lists for each machine type |

## Upstream sources

The repo pins two upstream projects, one commit each, in `upstream/UPSTREAM.json`.

| Name | Upstream | Where it lands here |
|------|----------|---------------------|
| `end4-pC` | [pctrade/end4-pC](https://github.com/pctrade/end4-pC) | `shell/` (the QuickShell UI) |
| `dots-hyprland` | [end-4/dots-hyprland](https://github.com/end-4/dots-hyprland) | `dots/base/home/` (non-shell configs) |

The pinned commits are in `upstream/UPSTREAM.json`. The TUI shows
`Updates: <names>` on the home screen when a pinned upstream has moved. Pick
**Maintain**, then **List end4 updates** to see the new commits. Nothing is
changed. See
[end4 sources](docs/end4.md).

`~/.config/quickshell/shell` is a symlink to `shell/`, made by `ensure_shell_link`.

Dotfiles are symlinks into the repo, one per file, so editing a live file edits the repo. Files listed in `copy_paths` (in `config.json`) stay copies, because apps rewrite them. Any file that is replaced is moved to `~/.local/state/dots-config-backups/`.

## Acknowledgements

The foundation of this setup, especially the Hyprland configuration and overall structure, is heavily inspired by and built upon the excellent work from [end-4's dotfiles](https://github.com/end-4/dots-hyprland).
