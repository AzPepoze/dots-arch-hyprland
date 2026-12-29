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

## Cheatsheet (Super+/)

Super+/ shows all your keyboard shortcuts, read live from Hyprland. Press Super+/ again or Esc to close it.

To list your own shortcut there, give it a description in the Hyprland config. The part before `:` is the group, for example `Window: Close`.

## App grid (Super+A)

Super+A shows all your installed apps in a panel the size of a maximized window, sorted by name. The grid is split into pages that slide sideways. Press Super+A again, press Esc or click outside it to close it.

| To | Do this |
|----|---------|
| Find an app | Type part of its name, or what it is, such as `web browser` |
| Pick an app | Arrow keys |
| Open an app | Enter, or click it |
| Change page | Page Up or Page Down, the mouse wheel, drag sideways, or click a dot at the bottom |

- **Code:** `shell/modules/ii/appGrid/`. Columns, rows, sizes and timing live in `AppGridConstants.qml`.

## System center (Super+G)

Super+G opens a full-screen panel over a slowly moving dark gradient. Press Super+G again or Esc to close it.

| Column | Shows |
|--------|-------|
| Left | CPU, RAM, GPU (AMD) and network graphs; sound with **Output** (speaker volume, per-app volume) and **Input** (mic) tabs, device picker at the bottom |
| Middle | Clock and date, the calendar, the music player |
| Right | Uptime, battery and Bluetooth device battery, PC-usage heatmap, tabs: **AI**, **Todo** (Google Tasks), **Timer**, **Stopwatch**, **Notes**, **Notifications** |

- **Calendar:** **Month** shows each event as a colored bar across its days; click a day to list its events on the right. **Schedule** lists the next 60 days that have events. The color comes from the event name, so the same name keeps its color.
- **Full screen calendar:** the arrows button in the calendar header shows only the calendar; press it again to go back. When the workspace key is Alt, Win+C opens the panel this way and closes it on a second press.
- **Code:** `shell/modules/ii/systemCenter/`. Sizes, gradient and timing live in `SystemCenterConstants.qml`.
- **PC-usage heatmap:** minutes per day are stored in `~/.local/state/quickshell/user/pc_usage.json`; the first run fills past days from `last`.

### Google Calendar and Google Tasks

The calendar, the **Todo** tab and the AI tools read and write your Google account, so changes sync with your phone and other devices.

Before you start: the packages `gnome-online-accounts`, `evolution-data-server` and `gnome-online-accounts-gtk` (the install's package list has them).

The installer's **Shell environment** item does steps 1 to 3 for you when no Google account is connected yet. To do them by hand:

1. Open the account window:

```
gnome-online-accounts-gtk
```

2. Click **Google**, sign in, and leave **Calendar** on. There is no Tasks switch: tasks come with the calendar.
3. Close the window. Within about 10 seconds the shell sees the new account and restarts the calendar service for you. To do it now, run:

```
systemctl --user restart evolution-source-registry
```

4. Press Super+G. Your events show in the calendar after a few seconds, and your tasks in the **Todo** tab.
If you installed `gnome-control-center` for this before, you can remove it with `sudo pacman -Rs gnome-control-center`. It pulls in GNOME's desktop parts, and your account stays.

- **How it works:** GNOME Online Accounts signs in, evolution-data-server syncs, and `shell/scripts/calendar/eds_calendar.py` reads and writes through it. `shell/services/CalendarSync.qml` re-reads the local copy every 5 minutes.
- **Reload:** the reload button at the right of the Win+G calendar pulls from Google first, then re-reads. It spins while it syncs.
- **Only Google sources are used.** Local calendars and task lists are skipped.
- **Not connected or failing:** with no Google source, or when the sources cannot be read, the calendar and the **Todo** tab show a title (**Google account not connected**, **Calendar packages not installed** or **Calendar error**), the reason, the steps to link a Google account, and **Open settings** and **Ask AI to help** buttons. Errors reading events or tasks show in the **Todo** tab's error row and the reload tooltip.
- **Comes back by itself:** while **Calendar packages not installed** shows, or while no Google source exists, the shell checks again every 10 seconds, so you do not need to restart the shell. With no Google source, it also watches `~/.config/goa-1.0/accounts.conf`: when a Google account appears there, it restarts `evolution-source-registry` once and reloads. The error stays on screen while it retries. Once a Google source exists, the retries stop and events and tasks reload.
- **Hide a calendar:** turn it off in evolution-data-server (for example in GNOME Calendar or Evolution). The panel shows only calendars that are on.
- **Command line** (also what the AI tools run):

```
python3 shell/scripts/calendar/eds_calendar.py events 2030-01-01 2030-01-07
python3 shell/scripts/calendar/eds_calendar.py tasks
python3 shell/scripts/calendar/eds_calendar.py sync
python3 shell/scripts/calendar/eds_calendar.py add-task "Buy milk" --dry-run
```

`--dry-run` prints what would be sent without sending it.

### AI tools

The AI chat (left sidebar and the **AI** tab) can call tools, several in one reply. Each call shows as a row with its state; click a row to see its output.

| Tool | Needs **Approve** |
|------|-------------------|
| `calendar_events`, `tasks_list`, `get_shell_config` | No |
| `calendar_add_event`, `calendar_update_event`, `calendar_delete_event`, `tasks_add`, `tasks_update`, `tasks_delete`, `tasks_complete`, `set_shell_config` | Yes |

The AI can add, change and delete events and tasks. Repeating events must be changed in Google Calendar.

Stuck?
- **No events or tasks:** run `python3 shell/scripts/calendar/eds_calendar.py sources`. `[]` means no Google account with Calendar or Tasks is on: redo steps 2 and 3.
- **"evolution-data-server is not installed":** run `sudo pacman -S --needed evolution-data-server gnome-online-accounts gnome-online-accounts-gtk`, then sign in (step 1).

## AI chat (OpenCode)

The AI chat is a desktop assistant. It is a client for [OpenCode](https://opencode.ai), a program that talks to AI models. The shell stores no providers, models or API keys: OpenCode owns them.

| Open it with | What you get |
|--------------|--------------|
| **Super+H** | A bar that slides up at the bottom of the screen. It grows into a small chat when you send something |
| Left sidebar, **Intelligence** page | The chat in the sidebar |
| The full screen button in the chat | Your chats on the left, the chat in the middle |
| Super+G, **AI** tab | The chat in the system center |

**Esc** closes the bar and the full screen chat.

Setup:
1. Install OpenCode (`opencode` on `PATH`).
2. Add a provider in a terminal: `opencode auth login`. Models come from your OpenCode config and `opencode auth`.
3. Open the chat. The shell starts `opencode serve` on a random localhost port with a random password, as a child process. It ends with the shell.

What the shell does when it starts the server:
- Working folder `$XDG_DATA_HOME/quickshell/ai` (default `~/.local/share/quickshell/ai`). OpenCode keeps chats per folder, so shell chats are separate from your terminal chats.
- Runs `shell/scripts/ai/opencode-serve.sh`, which links `<working folder>/.opencode/plugins/shell-tools.ts` to the running shell's plugin (`opencode/plugins/shell-tools.ts` in the shell folder) and `<working folder>/.opencode/opencode.json` to `opencode/opencode.json` in the shell folder (the permission rules). OpenCode loads plugins from the working folder's `.opencode/plugins/`, and project config from `.opencode/opencode.json`.
- Passes the shell's pid as `QS_SHELL_PID`. The script checks that pid every 2 s and stops the server when the shell is gone; a SIGTERM to the script stops it too.
- Starts again by itself: when the server exits or fails to start (for example `opencode` is missing), the shell tries again after 2 s, then 5 s, 10 s, and every 30 s after that. The delays reset after a successful start, and the last error stays on screen until then.
- Restarts the server when `shell/opencode/opencode.json` or `shell/opencode/plugins/shell-tools.ts` changes. If a reply is running, the restart waits until it ends.
- Writes the server pid to `$XDG_RUNTIME_DIR/quickshell-ai/server-<shell pid>.pid`. On start it stops the server named in that file (only if it is still `opencode serve`), so a `qs` reload that kills the script leaves no orphan server.
- Does not set `OPENCODE_CONFIG_DIR`. Providers and models from `~/.config/opencode` are used as is: OpenCode merges the shell's `opencode.json` into them.

Chats:
- Sessions live in OpenCode. The shell keeps only the last open session id (`states.ai.sessionId` in the shell's persistent state).
- Header: **☰** (chat list), chat title, **+** (new chat), full screen button.
- Message card: text box, attach button, model, effort, and a send button that becomes **Stop** while a reply runs. The effort button shows only for models that have effort levels.
- The model, effort, attach and command lists open inside the card, above the text box. In the model list, type to filter by name or provider, **Enter** picks the marked row, **Esc** closes.
- While a reply has not started: the model it waits for, and for how long.
- Under the messages: speed of the last reply in tokens per second, and how much of the model's context (the text it can hold at once) the chat uses.
- A new chat is saved when you send the first message. It keeps the current model and effort.
- The **Super+H** bar starts a new chat with your first message. If a reply is still running, it shows that chat instead.
- Chat list: opens over the whole chat area. With no sessions it shows "No chats yet".
- Chat list: click a row to switch. Point at a row to see its pencil (rename) and bin (delete, click twice).
- Hover a sent message to edit it (drops it and everything after, then sends the new text). Hover an answer to regenerate it or copy it.
- **Enter** sends, **Shift+Enter** adds a line.
- **Live updates:** messages are long-lived objects. Streamed text is collected and added to its own part every 50 ms, and only the last block of the reply is drawn again. The list is laid out from the bottom up, so it rests on the newest message. Do not add a jump to the end when a message arrives: that froze the whole shell.
- **Thinking and tool calls:** the thoughts and tool calls between two pieces of answer text are one small line such as `+ 1 thought, 2 calendar_events`; click it to open the run. Thoughts show "Thinking" while they stream and "Thought for Ns" when done; a pending permission is not shown here; see Permissions.
- **Waiting:** until the reply starts, three pulsing dots, the model name and the seconds waited show under your message.
- **Permissions:** every request that needs approval shows as a card above the message box with what will really happen: the event's title, day and time, or the task, setting or raw request. The card has Deny and Allow. Several requests show one after another, with a count. The shell never answers for you.
- **Calendar changes:** the card shows the item as it really is now, read from your calendar, and the change it would make. The change is refused if the item changed after the card was shown: read it again and ask again.
- **Read back:** after a change, the script reads the item again. The AI hears that it worked only when the read-back matches what was asked.
- **Undo bar:** after a calendar change the AI made, a bar above the message box says what changed, with **Undo** and a close button. It shows for one hour, or until you close it. Only the newest change is shown.
  - **Added** an event or task: Undo deletes it.
  - **Changed** an event or task: Undo puts back the old title, times, due day or done state.
  - **Deleted** an event or task: Undo creates it again as a new copy. Its guests' replies may be lost, and its uid changes.
  - **Marked as done:** Undo marks it not done.
  - Undo refuses if the item was edited after the AI's change. The bar then shows why, and the change stays for you to fix by hand.
- **Undo journal:** the changes are kept in `${XDG_STATE_HOME:-~/.local/state}/quickshell/ai-undo.json`. It keeps the last 10 changes.
- **Stopped or failed replies** show the reason under the reply.
- The current model is marked with a check. Opening the model list reloads it.
- With no model: the list shows ``No models. Run `opencode auth login` in a terminal, then reopen.``
- After start, the shell asks for the models every 2 s, up to 15 tries, until the current model is found.

Stuck?
- **Chat says "OpenCode server is not reachable" or "did not start":** run `opencode serve --help` in a terminal; check that `opencode` is on `PATH`.
- **Model list is empty:** run `opencode auth login`, then reopen the chat.

### Commands

Type `/` in the text box to open the list. Arrow keys move, **Enter** picks.

| Command | What it does |
|---------|--------------|
| `/new` | Start a new chat |
| `/compact` | Summarize the chat to free up context |
| `/fork` | Copy this chat into a new one |
| `/undo` | Take back your last message |
| `/models` | Choose a model |
| `/effort` | Choose the thinking effort |
| `/sessions` | Show your chats (not in the bar or full screen) |
| `/rename` | Rename this chat: type the new name after it |
| `/delete` | Delete this chat. Press **Enter** twice |

The list also has every command your OpenCode offers, and your own. Commands made for coding, such as `/init` and `/review`, expect a project folder, and the shell chat runs in its own folder, so use them in a terminal. OpenCode's `/share` and `/redo` are missing because its server has no call for them.

### What the assistant knows about your desktop

Before each message the shell sends a short summary (at most 2,000 characters) to the model you chose, when it changed since the last message. If that model runs online, the summary goes to its provider.

| Sent by itself | Turn off with |
|----------------|---------------|
| Date and time | Always sent |
| Active window and open apps, with window titles | `windows` |
| Today's events and open tasks | `calendar` |
| Music that is playing | `media` |
| Weather | `weather` |
| Basic system info | `system` |

The switches are in `~/.config/illogical-impulse/config.json`, under `sidebar.ai.context`. Set one to `false` to stop sending it:

```json
"sidebar": { "ai": { "context": { "windows": false } } }
```

The clipboard and selected text are never sent by themselves. Click the attach button and choose **Clipboard** or **Selected text** to add them to your next message.

- **Code:** `shell/services/AiContext.qml` builds the summary, `shell/services/AiAttachments.qml` reads the clipboard.
- **Assistant instructions:** the `assistant` agent in `shell/opencode/opencode.json`. It reads and searches files without asking, asks before it runs a command or changes a file, and has no skills, subagents or image and video generation. It can also search the web and use the shell tools below. It can read private files without a prompt, and it also reads web pages. Your normal `opencode` in a terminal is not changed.
- **`CLAUDE.md` is not sent:** the server starts with `OPENCODE_DISABLE_CLAUDE_CODE=1`.

### Code layout

| Path | What it is |
|------|------------|
| `shell/services/Ai.qml` | Chats, messages, streaming, commands |
| `shell/services/OpenCode.qml` | Server start, requests and events |
| `shell/modules/ii/sidebarLeft/aiChat/AiChatView.qml` | The chat view every place uses |
| `shell/modules/ii/sidebarLeft/aiChat/markdown/` | How replies are drawn. Sizes and spacing are in `constants.js` |
| `shell/modules/ii/aiPanel/` | Full screen chat and the bottom bar |

Open them from a script:

```
qs -c shell ipc call aiPanel toggleBar
qs -c shell ipc call aiPanel toggleFullscreen
```

### OpenCode shell tools plugin

`shell/opencode/plugins/shell-tools.ts` is an OpenCode plugin that adds the calendar tools (`calendar_events`, `tasks_list`, `calendar_add_event`, `calendar_update_event`, `calendar_delete_event`, `tasks_add`, `tasks_update`, `tasks_delete`, `tasks_complete`) and the shell config tools (`get_shell_config`, `set_shell_config`). Calendar tools run `shell/scripts/calendar/eds_calendar.py`. Config tools run `qs ipc --pid $QS_SHELL_PID call shellConfig get|set` (or `qs -c shell ipc call shellConfig get|set` when `QS_SHELL_PID` is unset), served by `shell/services/ShellConfigIpc.qml`. An unknown key or a value of the wrong type is refused. A failed tool call returns the error text and what to do. The write tools (`calendar_add_event`, `calendar_update_event`, `calendar_delete_event`, `tasks_add`, `tasks_update`, `tasks_delete`, `tasks_complete`, `set_shell_config`) ask OpenCode's permission system before they run. The update, delete and complete tools first read the current item, so the approval card shows its real title and time. OpenCode runs a plugin tool with no prompt unless a permission rule matches it, so `shell/opencode/opencode.json` has an `ask` rule for each of them. The same file asks before OpenCode's built-in `shell` (commands) and `edit` (edit, write and patch) actions. The `assistant` agent repeats both `ask` rules and allows `read`, `glob`, `grep` and `external_directory` without asking. It denies skills, subagents, questions and image or video generation. A tool with `needsApproval: true` in the plugin must also have its rule in that file.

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
