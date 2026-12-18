[Back to README](../README.md)

# Quickshell

Quickshell is a toolkit for building desktop shells, such as bars, panels and menus, on Wayland. This repo ships its own QuickShell UI in `shell/`, based on the [end4-pC](https://github.com/pctrade/end4-pC) project. End-4's `quickshell/ii` adds the files that `shell/` lacks. The shell name is `shell`, so it runs with `quickshell -c shell`.

> [!NOTE]
> Terms used here:
>
> | Term | Meaning |
> |------|---------|
> | Shell | The bar, panels and menus drawn on top of the desktop |
> | `ii` | The upstream end-4 shell. Only the files `shell/` lacks come from it |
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

The shell is in `shell/`. Its changes (game mode toggle, Super+V panels, kded6 handling, live wallpaper auto-hide) are plain commits in this repo, not patches. The Hyprland shadow setting is the only patch toggle.

-    **Widget config:** the live `~/.config/illogical-impulse/config.json` (bar/topbar, widgets, theme) is saved at `dots/base/home/config/illogical-impulse/` and deployed like any other dotfile. After tweaking widgets, copy it back and commit. `load_configs.sh` preserves the live file (and `pinned.json`) on update, with a backup in `~/.local/state/dots-config-backups/`; `--force-config` overwrites it.
-    **Hyprland shadow:** `patch_hypr_shadow_render_power` sets `render_power` to `4` in the upstream `~/.config/hypr/hyprland/general.lua`. Upstream ships `10`, which Hyprland rejects (the maximum is 4). Set `patch_hypr_shadow_render_power` to `false` in `config.json` to turn it off.
-    **Thai layout:** `us,th` plus Shift+Alt switching lives in `custom/general.lua` and `custom/keybinds.lua`.
-    **Live wallpaper engine:** when `linux-wallpaperengine` puts its own layer on the screen, the shell detects it and hides its background image and blur so the live wallpaper shows through. There is no setting; it follows the engine layer automatically. Desktop widgets stay visible.

> [!WARNING]
> The shell must not override Hyprland input settings. Keep `require("hyprland.shellOverrides.main")` commented out in `~/.config/hypr/hyprland.lua`. That file is upstream-owned, so an update may turn it back on.

| Config key | Default | What it controls |
|------------|---------|------------------|
| `ensure_shell_link` | on | Link `~/.config/quickshell/shell` to `shell/` if missing |
| `patch_hypr_shadow_render_power` | on | Shadow `render_power` fix |

## Lock screen

The lock screen (`shell/modules/ii/lock/LockSurface.qml`) has two views.

| View | Shows |
|------|-------|
| Idle | Sharp wallpaper, big stacked clock bottom left, song and battery chips bottom right (battery only below 30% or while charging) |
| Typing | Blurred wallpaper, small clock top center, password box with the keyboard layout chip |

- **Typing anywhere:** keys go straight to the password box, no click needed. An empty box returns to the idle view.
- **Live wallpaper:** with `linux-wallpaperengine` running, the idle view shows it through the lock. On each typing start the lock hides its own parts for about 0.1 s, grabs one frame of the screen, and fades in that frame blurred. Compositor blur behind a lock surface does not work, so a grabbed frame is the only way to blur it.
- **Unlock animation:** `unlockAnimationMs` on `LockScreen` (350 ms for this lock) delays the real unlock so the surface can animate out. The waffle lock leaves it at 0.
- **Colors:** from the shell theme (`Appearance.m3colors`).

> [!WARNING]
> Do not save shell files while the screen is locked. The shell reloads, drops its lock surface, and Hyprland stays locked. To recover, switch to a text console (Ctrl+Alt+F3), log in, and run `qs -c shell ipc call lock activate`.

## Notification history

The right sidebar's Notifications section has a **History** button. It opens a full-screen panel with one column per app. Each column scrolls up and down, and the row of columns scrolls left and right with the mouse wheel. Escape or a click outside the columns closes it.

- **IPC:** `qs -p ~/.config/quickshell/shell ipc call notificationHistory toggle` (also `open` and `close`)
- **Retention:** notifications older than `notifications.historyHours` are removed (default 24). Set it in Bar > Notifications > History kept (hours).
- **Keep on screen:** right-click a notification to keep it on screen. A kept notification matches by app and title, never times out, and stays until dismissed. Right-click again to undo it, or remove the rule in Bar > Notifications.
- **Popup stack:** each app shows up to `notifications.stackCount` popups (default 5), and several apps show at once. Set it in Bar > Notifications > Popups shown per app.

## Crash log

Hyprland starts the shell through `hyprland/scripts/qs-run.sh`, and so does `CTRL + SUPER + R`. The wrapper runs `qs -c <config>` in the foreground, saves its output and records how it exited.

| Path | What it is |
|------|------------|
| `~/.local/state/quickshell-dots/qs-YYYYmmdd-HHMMSS.log` | One file per run. The newest 10 are kept |
| `~/.local/state/quickshell-dots/latest.log` | Symlink to the newest run |

The path uses `$XDG_STATE_HOME` when it is set.

Read the last run:

```bash
less ~/.local/state/quickshell-dots/latest.log
```

Find the runs that crashed:

```bash
grep -l "CRASH suspected" ~/.local/state/quickshell-dots/qs-*.log
```

Each wrapper line looks like `2026-11-30T12:00:00 [ERROR] [qs-run] CRASH suspected`. The exit class decides the level:

| Exit | Level | Meaning |
|------|-------|---------|
| 0 | INFO | Exited normally |
| 143, 130, 129 | INFO | Stopped by SIGTERM, SIGINT or SIGHUP (expected, for example `killall qs`) |
| Anything else, such as 134 (SIGABRT) or 139 (SIGSEGV) | ERROR | `CRASH suspected`, with coredump details if `coredumpctl` has them |

> [!NOTE]
> For a suspected crash the log also lists the newest folder in `~/.cache/quickshell/crashes`, when it exists, and the first lines of its log files.

> [!WARNING]
> The log holds shell output, paths and the Hyprland instance ID. Check it before you paste it anywhere.
