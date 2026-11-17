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

3. Start the menu:

   ```bash
   bash main.sh
   ```

4. Pick **Run Package Installer** for a first-time setup. See [install](docs/install.md).

5. Later, pick **Update System** to update. See [update](docs/options.md#updatesh).

## More

| Topic | What it covers |
|-------|----------------|
| [Install](docs/install.md) | What the installer does, step by step |
| [Build](docs/build.md) | How the menu app is built |
| [Options](docs/options.md) | `config.json` keys and script flags |
| [Layout](docs/layout.md) | What each folder holds |
| [Development](docs/development.md) | How to add a menu item, helper or install module |
| [Quickshell](docs/quickshell.md) | The default shell, its settings and patches |
| [Customization](docs/customization.md) | Override any dotfile with `dots-custom` |
| [Laptop](docs/laptop.md) | Suspend, lid handling, power profiles and Wi-Fi fix |
| [Package profiles](data/packages/README.md) | Package lists for each machine type |

## Acknowledgements

The foundation of this setup, especially the Hyprland configuration and overall structure, is heavily inspired by and built upon the excellent work from [end-4's dotfiles](https://github.com/end-4/dots-hyprland).
