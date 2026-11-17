[Back to README](../README.md)

# Install

The installer sets up a new Arch system. You run it from the terminal menu.

> [!WARNING]
> The installer changes the system. It installs packages, enables services
> and writes config files. Read each item before you confirm it.

## Start it

1. Make sure [config.json](options.md#configjson) exists.
2. Run `bash main.sh` from the repo folder.
3. Pick **Run Package Installer**.
4. Pick the items you want. Each item shows a short description.

## Modules

The installer runs one module per group. Each module is a file in `install/`.

| Order | File | Group |
|-------|------|-------|
| 1 | `install/01-core.sh` | Core |
| 2 | `install/02-package_management.sh` | Package Management |
| 3 | `install/03-system.sh` | System |
| 4 | `install/04-desktop_theming.sh` | Desktop & Theming |
| 5 | `install/05-applications.sh` | Applications |
| 6 | `install/06-hardware.sh` | Hardware & Peripherals |
| 7 | `install/07-power_stack.sh` | Session, Power & Graphics Profiles |

Package lists live in [data/packages](../data/packages/README.md).

## Next steps

- Set your model and options with **Open Configuration Editor**. See [options](options.md).
- Load your dotfiles with **Load Dotfile Configurations**.
- Keep the system current with **Update System**. See [options](options.md#updatesh).
