[Back to README](../README.md)

# Quickshell

Quickshell is a toolkit for building desktop shells, such as bars, panels and menus, on Wayland. This repo uses a fork of the [end-4 shell](https://github.com/end-4/dots-hyprland) called **end4-pC**.

> [!NOTE]
> Terms used here:
>
> | Term | Meaning |
> |------|---------|
> | Shell | The bar, panels and menus drawn on top of the desktop |
> | `ii` | The upstream end-4 shell config folder |
> | Patch | A script that edits upstream files after an update |

## Default shell

The default shell is [end4-pC](https://github.com/pctrade/end4-pC). Set it in `dots/base/home/config/hypr/custom/variables.lua`:

```lua
qsConfig=end4-pC
```

Toggle shell settings with `SUPER + escape`.

Both install and update find the shell with `ensure_end4_shell` in `tools/utils/load_helpers.sh`:

| State | Action |
|-------|--------|
| Folder missing | Clone it |
| Folder present | Run `git pull --ff-only` |

To turn this off, set this in `config.json`:

```json
"ensure_end4_shell": false
```

> [!WARNING]
> Upstream `exp-update` replaces all of `~/.config/quickshell/`. `update_dots_hyprland` backs up and restores `end4-pC` around that step, so it does not re-clone the shell on every update.

## Settings

The end4-pC shell lives in `end4/end4-pC/`, with its upstream history. Its changes (game mode toggle, Super+V panels, kded6 handling) are separate commits. `~/.config/quickshell/end4-pC` is a symlink to that folder.

-    **Widget config:** the live `~/.config/illogical-impulse/config.json` (bar/topbar, widgets, theme) is saved at `dots/base/home/config/illogical-impulse/` and deployed like any other dotfile. After tweaking widgets, copy it back and commit.
-    **Hyprland shadow:** `patch_hypr_shadow_render_power` sets `render_power` to `4` in the upstream `~/.config/hypr/hyprland/general.lua`. Upstream ships `10`, which Hyprland rejects (the maximum is 4). Disable it with `patch_hypr_shadow_render_power` in `config.json`.
-    **Thai layout:** `us,th` plus Shift+Alt switching lives in `custom/general.lua` and `custom/keybinds.lua`.

> [!WARNING]
> The shell must not override Hyprland input settings. Keep `require("hyprland.shellOverrides.main")` commented out in `~/.config/hypr/hyprland.lua`. That file is upstream-owned, so an update may turn it back on.

| Config key | Default | What it controls |
|------------|---------|------------------|
| `ensure_end4_shell` | on | Clone or pull the end4-pC shell |
| `patch_hypr_shadow_render_power` | on | Shadow `render_power` fix |
