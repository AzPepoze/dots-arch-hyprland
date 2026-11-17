[Back to README](../README.md)

# Build

The menu is a Go program in `tui/`. `main.sh` builds it each time you run it.

```text
main.sh
  |- install Go with pacman if missing
  |- git pull
  |- go build  ->  tui/tui-app
  |- run tui/tui-app
```

## Build by hand

```bash
cd ~/dots-arch-hyprland/tui
go build -o tui-app ./cmd/dots
./tui-app
```

## Commands

The app takes one optional argument:

| Command | Opens |
|---------|-------|
| `menu` | Home screen (default) |
| `install` | Package installer |
| `config` | Configuration editor |

> [!NOTE]
> The app needs `config.json` in the repo root. It finds the repo by
> looking for that file. See [options](options.md#configjson).
