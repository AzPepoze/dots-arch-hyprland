---
name: dots-shell-testing
description: Test QuickShell shell changes in this dots repo safely, in a hidden nested Hyprland with a headless output, never on the user's live desktop. Use before running, screenshotting or checking any change under shell/.
---

# Testing the shell without touching the live desktop

A test shell started on the live session draws over the user's screen, can run first-run scripts (welcome window, wallpaper switch) and can receive stray input. Test only inside a hidden nested Hyprland.

## Rules

- **Never on the live session.** Before starting `qs`, `grim` or `hyprctl`, source the nested env file and check `echo $WAYLAND_DISPLAY` is the nested display it printed. Abort otherwise.
- **No input tools** (`ydotool`, `wtype`, `xdotool`) at all: they go to the user's focused window. Drive the shell with IPC, or with a temporary IPC function in a copy.
- **Never edit the repo for test hooks.** `shell/` hot-reloads the live shell. Copy the tree and add hooks to the copy:

```
cp -r shell <scratch>/shell
```

- **Kill only what you started**, by pid. Never touch the live shell (`qs -c shell`).
- **No writes to the user's Google account** while testing; use `--dry-run` or a mock.

## Steps

1. Start the nested Hyprland (reuses a running one):

```
ENV_FILE=$(tools/nested_hyprland.sh start)
```

2. Make a scratch profile so the welcome window and wallpaper scripts don't run:

```
C=<scratch>/qs; mkdir -p $C/{config,state,cache,data}/ $C/state/quickshell/user
echo greeted > $C/state/quickshell/user/first_run.txt
```

3. Start the test shell inside it (source the env file in the same command):

```
source "$ENV_FILE"; XDG_CONFIG_HOME=$C/config XDG_STATE_HOME=$C/state XDG_CACHE_HOME=$C/cache XDG_DATA_HOME=$C/data qs -p <scratch>/shell -v > $C/qs.log 2>&1 &
```

4. Focus the headless output, then open a panel on it by pid. Panels open on the focused monitor; without the focus step they land on the hidden nested window output and the screenshot is empty:

```
source "$ENV_FILE"; hyprctl dispatch "hl.dsp.focus({ monitor = \"QSTEST\" })"
source "$ENV_FILE"; qs -p <scratch>/shell ipc --pid <pid> call systemCenter toggle
```

5. Screenshot the headless output and read the image:

```
source "$ENV_FILE"; grim -o QSTEST $C/shot.png
```

6. Check the full log for lines from the changed files, then stop your shell. Stop the nested Hyprland when done:

```
tools/nested_hyprland.sh stop
```

## Gotchas

- Check a panel's monitor with `hyprctl layers` (nested env sourced): its namespace must sit under `QSTEST`.
- `start` adds a live window rule (class `aquamarine`) so the nested window opens straight on `special:qstest` with no focus change. It stays until Hyprland reloads its config.
- Only the headless output `QSTEST` renders; the nested window itself is hidden on `special:qstest`, so `grim` on its other output fails.
- The scratch profile has no user config, so some panels show defaults (no API keys, default theme).
- `qmllint` gives no usable signal here (silent on broken files). The real checks are the `qs -v` log and screenshots.
- For AI chat tests the shell starts its own opencode server. Isolate it with scratch XDG_DATA_HOME/XDG_STATE_HOME and copy only ~/.local/share/opencode/auth.json into the scratch data dir; never print key contents.
