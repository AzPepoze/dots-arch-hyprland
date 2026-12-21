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

## System center (Super+G)

Super+G opens a full-screen panel over a slowly moving dark gradient. Press Super+G again or Esc to close it.

| Column | Shows |
|--------|-------|
| Left | CPU, RAM, GPU (AMD) and network graphs; sound with **Output** (speaker volume, per-app volume) and **Input** (mic) tabs, device picker at the bottom |
| Middle | Clock and date, the calendar, the music player |
| Right | Uptime, battery and Bluetooth device battery, PC-usage heatmap, tabs: **AI**, **Todo** (Google Tasks), **Timer**, **Stopwatch**, **Notes**, **Notifications** |

- **Calendar:** **Month** shows each event as a colored bar across its days; click a day to list its events on the right. **Schedule** lists the next 60 days that have events. The color comes from the event name, so the same name keeps its color.
- **Code:** `shell/modules/ii/systemCenter/`. Sizes, gradient and timing live in `SystemCenterConstants.qml`.
- **PC-usage heatmap:** minutes per day are stored in `~/.local/state/quickshell/user/pc_usage.json`; the first run fills past days from `last`.

### Google Calendar and Google Tasks

The calendar, the **Todo** tab and the AI tools read and write your Google account, so changes sync with your phone and other devices.

Before you start: the packages `gnome-online-accounts`, `evolution-data-server` and `gnome-control-center` (the install's package list has them).

The installer's **Shell environment** item does steps 1 to 3 for you when no Google account is connected yet. To do them by hand:

1. Open the account window. It normally runs only on GNOME, so the command tells it you are on GNOME:

```
XDG_CURRENT_DESKTOP=GNOME gnome-control-center online-accounts
```

2. Click **Google**, sign in, and leave **Calendar** on.
3. Close the window, then restart the calendar service so it sees the new account:

```
systemctl --user restart evolution-source-registry
```

4. Press Super+G. Your events show in the calendar after a few seconds, and your tasks in the **Todo** tab.
5. Remove the sign-in window once the account works. It is only needed to sign in. This also removes GNOME's desktop parts (GNOME Shell, mutter, GNOME Session), which change the theme and file dialogs. Your Google account and calendar stay:

```
sudo pacman -Rs gnome-control-center
```

   Type `y` when pacman asks. Check it worked: step 4 still shows your events.

- **How it works:** GNOME Online Accounts signs in, evolution-data-server syncs, and `shell/scripts/calendar/eds_calendar.py` reads and writes through it. `shell/services/CalendarSync.qml` refreshes every 5 minutes.
- **Only Google sources are used.** Local calendars and task lists are skipped.
- **Not connected:** with no Google source, or a failed source read, the calendar and the **Todo** tab show the steps to link a Google account, with **Open settings** and **Ask AI to help** buttons.
- **Hide a calendar:** turn it off in evolution-data-server (for example in GNOME Calendar or Evolution). The panel shows only calendars that are on.
- **Command line** (also what the AI tools run):

```
python3 shell/scripts/calendar/eds_calendar.py events 2030-01-01 2030-01-07
python3 shell/scripts/calendar/eds_calendar.py tasks
python3 shell/scripts/calendar/eds_calendar.py add-task "Buy milk" --dry-run
```

`--dry-run` prints what would be sent without sending it.

### AI tools

The AI chat (left sidebar and the **AI** tab) can call tools, several in one reply. Each call shows as a row with its state; click a row to see its output.

| Tool | Needs **Approve** |
|------|-------------------|
| `calendar_events`, `tasks_list`, `get_shell_config` | No |
| `calendar_add_event`, `tasks_add`, `tasks_complete`, `set_shell_config` | Yes |

Stuck?
- **No events or tasks:** run `python3 shell/scripts/calendar/eds_calendar.py sources`. Empty output means the account is not synced yet: redo step 3.
- **"Running gnome-control-center is only supported under GNOME":** the command in step 1 was run without `XDG_CURRENT_DESKTOP=GNOME`.

## AI chat (OpenCode)

The AI chat (left sidebar **Intelligence** page and the right panel **AI** tab) is a client for [OpenCode](https://opencode.ai). The shell stores no providers, models or API keys: OpenCode owns them.

Setup:
1. Install OpenCode (`opencode` on `PATH`).
2. Add a provider in a terminal: `opencode auth login`. Models come from your OpenCode config and `opencode auth`.
3. Open the chat. The shell starts `opencode serve` on a random localhost port with a random password, as a child process. It ends with the shell.

What the shell does when it starts the server:
- Working folder `$XDG_DATA_HOME/quickshell/ai` (default `~/.local/share/quickshell/ai`). OpenCode keeps chats per folder, so shell chats are separate from your terminal chats.
- Runs `shell/scripts/ai/opencode-serve.sh`, which links `<working folder>/.opencode/plugins/shell-tools.ts` to the running shell's plugin (`opencode/plugins/shell-tools.ts` in the shell folder) and `<working folder>/.opencode/opencode.json` to `opencode/opencode.json` in the shell folder (the permission rules). OpenCode loads plugins from the working folder's `.opencode/plugins/`, and project config from `.opencode/opencode.json`.
- Passes the shell's pid as `QS_SHELL_PID`. The script checks that pid every 2 s and stops the server when the shell is gone; a SIGTERM to the script stops it too.
- Writes the server pid to `$XDG_RUNTIME_DIR/quickshell-ai/server-<shell pid>.pid`. On start it stops the server named in that file (only if it is still `opencode serve`), so a `qs` reload that kills the script leaves no orphan server.
- Does not set `OPENCODE_CONFIG_DIR`. Providers and models from `~/.config/opencode` are used as is: OpenCode merges the shell's `opencode.json` into them.

Chats:
- Sessions live in OpenCode. The shell keeps only the last open session id (`states.ai.sessionId` in the shell's persistent state).
- Header: model picker (grouped by provider, with the context limit), session title, **☰** (chat list), **+** (new chat). The picker's popup is capped to the space above the chat area's bottom edge and scrolls. Its search field (fixed at the top, focused on open, cleared on close) filters models by name, id or provider, case-insensitive; groups with no match are hidden and "No models match" shows if none match. **Enter** picks the first visible model, **Esc** closes.
- Chat list: opens over the whole chat area (its header replaces the chat header); the chat header and messages are hidden while it is open. The model picker closes when it opens. With no sessions it shows "No chats yet".
- Chat list: click a row to switch, pencil to rename, bin to delete (click twice).
- Hover a sent message to edit it (drops it and everything after, then sends the new text). Hover an answer to regenerate it or copy it.
- **Enter** sends, **Shift+Enter** adds a line.
- **Live updates:** streamed text and reasoning deltas are appended to the open reply in place, with no reload. The chat reloads (at most every 150 ms) when a part ends, on tool and permission events, when a run starts or ends, and on session list changes.
- **Thinking:** a reasoning part shows as a "Thinking" block above the answer, expanded with the live text while streaming. When it ends it collapses to "Thought for Ns"; click it to expand.
- **Waiting:** while a run is busy and the reply has no text yet, a pulsing "…" shows under the latest message.
- **Permissions:** an edit or other permission request shows Allow and Deny in its tool row, or in a banner above the input when no row matches. The shell never answers for you.
- The current model is marked with a check. Opening the picker reloads the model list.
- With no model: the picker shows ``No models. Run `opencode auth login` in a terminal, then reopen.``
- After start, the shell retries the model list every 2 s, up to 15 tries, until OpenCode returns models.

Stuck?
- **Chat says "OpenCode server is not reachable" or "did not start":** run `opencode serve --help` in a terminal; check that `opencode` is on `PATH`.
- **Picker is empty:** run `opencode auth login`, then reopen the chat.

### OpenCode shell tools plugin

`shell/opencode/plugins/shell-tools.ts` is an OpenCode plugin that adds the calendar tools (`calendar_events`, `tasks_list`, `calendar_add_event`, `tasks_add`, `tasks_complete`) and the shell config tools (`get_shell_config`, `set_shell_config`). Calendar tools run `shell/scripts/calendar/eds_calendar.py`. Config tools run `qs ipc --pid $QS_SHELL_PID call shellConfig get|set` (or `qs -c shell ipc call shellConfig get|set` when `QS_SHELL_PID` is unset), served by `shell/services/ShellConfigIpc.qml`. The write tools (`calendar_add_event`, `tasks_add`, `tasks_complete`, `set_shell_config`) ask OpenCode's permission system before they run. OpenCode runs a plugin tool with no prompt unless a permission rule matches it, so `shell/opencode/opencode.json` has an `ask` rule for each of them. The same file asks before OpenCode's built-in `shell` (commands) and `edit` (edit, write and patch) actions. A tool with `needsApproval: true` in the plugin must also have its rule in that file.

The plugin and the config load only in the shell's working folder, `<working folder>/.opencode/`. The shell links both there on each server start. Normal OpenCode in any other folder loads neither, and no environment variable is needed.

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
