# Az Arch Hyprland Dotfiles

Personal dotfiles for Arch Linux with the Hyprland window manager. The setup
starts from [end-4's dotfiles](https://github.com/end-4/dots-hyprland) and adds
packages, system tweaks and a terminal menu (TUI) that runs everything.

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

-   Automated setup of [end-4's dotfiles](https://github.com/end-4/dots-hyprland), apps, command-line tools and system services.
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
| [Quickshell](docs/quickshell.md) | The default shell, its settings and patches |
| [Customization](docs/customization.md) | Override any dotfile with `dots-custom` |
| [Laptop](docs/laptop.md) | Suspend, lid handling, power profiles and Wi-Fi fix |
| [Package profiles](data/packages/README.md) | Package lists for each machine type |

## Upstream sources

The `end4/` folder holds two upstream projects, combined with their full history:

| Folder | Upstream | What this repo uses it for |
|--------|----------|----------------------------|
| `end4/dots-hyprland/` | [end-4/dots-hyprland](https://github.com/end-4/dots-hyprland) | The installer and the `ii` shell |
| `end4/end4-pC/` | [pctrade/end4-pC](https://github.com/pctrade/end4-pC) | The `end4-pC` QuickShell shell, with three local fixes |

The local fixes in `end4/end4-pC/` are separate commits:

- keep kded6 running so the BlueZ agent stays up
- keep the Super+V panels open when Super is released
- route the game mode toggle through the Hyprland script

A scheduled workflow (`.github/workflows/sync-upstream.yml`) checks both upstreams every day. When one has new commits, it opens a pull request for you to review and merge.

`~/.config/quickshell/end4-pC` is a symlink to `end4/end4-pC/`.

## Acknowledgements

The foundation of this setup, especially the Hyprland configuration and overall structure, is heavily inspired by and built upon the excellent work from [end-4's dotfiles](https://github.com/end-4/dots-hyprland).
