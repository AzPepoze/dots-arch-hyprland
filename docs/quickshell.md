[Back to README](../README.md)

# Quickshell

Quickshell is a toolkit for building desktop shells, such as bars, panels and menus, on Wayland. This repo ships its own QuickShell UI in `shell/`, based on the [end4-pC](https://github.com/pctrade/end4-pC) project. The shell name is `shell`, so it runs with `quickshell -c shell`.

> [!NOTE]
> Terms used here:
>
> | Term | Meaning |
> |------|---------|
> | Shell | The bar, panels and menus drawn on top of the desktop |
> | `ii` | The upstream end-4 shell. It is not in this repo |
> | Patch | A script that edits upstream files after an update |

## Default shell

The default shell is `shell/`. Set it in `dots/base/home/config/hypr/custom/variables.lua`:

```lua
hl.env("qsConfig", "shell")
```

Toggle shell settings with `SUPER + escape`.

`~/.config/quickshell/shell` is a symlink to `shell/`. `ensure_shell_link` creates it if it is missing:

| State | Action |
|-------|--------|
| Link missing | Create it, pointing at `shell/` |
| Link present | Leave it as it is |

To turn this off, set this in `config.json`:

```json
"ensure_shell_link": false
```

> [!WARNING]
> Upstream `exp-update` replaces all of `~/.config/quickshell/`, which removes the link. The next load runs `ensure_shell_link` again.

## Settings

The shell is in `shell/`. Its changes (game mode toggle, Super+V panels, kded6 handling) are plain commits in this repo, not patches. The Hyprland shadow setting is the only patch toggle.

-    **Widget config:** the live `~/.config/illogical-impulse/config.json` (bar/topbar, widgets, theme) is saved at `dots/base/home/config/illogical-impulse/` and deployed like any other dotfile. After tweaking widgets, copy it back and commit.
-    **Hyprland shadow:** `patch_hypr_shadow_render_power` sets `render_power` to `4` in the upstream `~/.config/hypr/hyprland/general.lua`. Upstream ships `10`, which Hyprland rejects (the maximum is 4). Set `patch_hypr_shadow_render_power` to `false` in `config.json` to turn it off.
-    **Thai layout:** `us,th` plus Shift+Alt switching lives in `custom/general.lua` and `custom/keybinds.lua`.

> [!WARNING]
> The shell must not override Hyprland input settings. Keep `require("hyprland.shellOverrides.main")` commented out in `~/.config/hypr/hyprland.lua`. That file is upstream-owned, so an update may turn it back on.

| Config key | Default | What it controls |
|------------|---------|------------------|
| `ensure_shell_link` | on | Link `~/.config/quickshell/shell` to `shell/` if missing |
| `patch_hypr_shadow_render_power` | on | Shadow `render_power` fix |
