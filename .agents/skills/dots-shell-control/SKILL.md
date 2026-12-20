---
name: dots-shell-control
description: Drive the running QuickShell shell of this dots repo (Hyprland desktop): list and call its IPC functions (system center, sidebars, media, wallpaper...), find its logs. Use when asked to open, toggle or control a shell panel, or to see why the shell misbehaves.
---

# Controlling the running shell

The shell is QuickShell, config `shell` (`~/.config/quickshell/shell` links to `shell/` in this repo). Hyprland starts it at login through `hyprland/scripts/qs-run.sh`.

## Rules

- **The live shell is the user's desktop.** Calling IPC on it shows things on their screen. Do it only when the user asked for that action.
- **Never kill or restart the live shell** unless the user asks. Editing files under `shell/` hot-reloads it at once, so never put temporary test code in the repo: test in a copy (see the `dots-shell-testing` skill).

## IPC

List every target and function the running shell offers (always current, so read it instead of guessing):

```
qs -c shell ipc show
```

Call one:

```
qs -c shell ipc call <target> <function> [args]
```

Common ones:

| Target | Function | Does |
|---|---|---|
| `systemCenter` | `toggle` | Win+G system center |
| `sidebarLeft` / `sidebarRight` | `toggle`, `open`, `close` | Sidebars (left holds the AI chat) |
| `mpris` | `playPause`, `next`, `previous` | Media |
| `notificationHistory` | `toggle` | Notification history |
| `wallpapers` | `apply <path>` | Set the wallpaper |

Hyprland keybinds reach the shell through global shortcuts (`hl.dsp.global("quickshell:<name>")`). Repo-owned binds live in `dots/base/home/config/hypr/custom/keybinds.lua`; `hypr/hyprland/` is upstream-owned and overwritten on sync.

## Logs

- Current run: `~/.local/state/quickshell-dots/latest.log` (from `qs-run.sh`).
- Crash dumps: `~/.cache/quickshell/crashes/`.
- Read the whole log section for a run, not only the tail. Known noise, not caused by new code: `[Cliphist] Failed to refresh`, `BarContent.qml ... read-only property "mirrored"`, the Qt build version mismatch warning.

## State files

- Shell state: `~/.local/state/quickshell/user/` (AI chats in `ai/chats/`, PC usage in `pc_usage.json`).
- User config: `~/.config/illogical-impulse/config.json` (a copy, not a link; `tools/load_configs.sh` preserves it).
