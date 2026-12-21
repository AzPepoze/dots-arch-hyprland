---
name: dots-shell-testing
description: Test QuickShell shell changes in this dots repo safely, in a hidden nested Hyprland with a headless output, never on the user's live desktop. Use before running, screenshotting or checking any change under shell/.
---

# Testing the shell without touching the live desktop

A test shell started on the live session draws over the user's screen, can run first-run scripts (welcome window, wallpaper switch) and can receive stray input. Test only inside a hidden nested Hyprland.

## Rules

- **Never on the live session.** Before starting `qs`, `grim` or `hyprctl`, source the nested env file and check `echo $WAYLAND_DISPLAY` is the nested display it printed. Abort otherwise.
- **If the env file is missing, stop.** Never run `hyprctl`, `qs` or `grim` without sourcing it: without it they hit the live session.
- **Parallel agents use their own instance name.** Pass the same `<name>` to `start`, `stop` and `env`. Each name has its own state dir (`$XDG_RUNTIME_DIR/dots-nested-hyprland/<name>/`), and `stop` only stops that instance. Never stop another name's instance.
- **No input tools** (`ydotool`, `wtype`, `xdotool`) at all: they go to the user's focused window. Drive the shell with IPC, or with a temporary IPC function in a copy.
- **Never edit the repo for test hooks.** `shell/` hot-reloads the live shell. Copy the tree and add hooks to the copy:

```
cp -r shell <scratch>/shell
```

- **Kill only what you started**, by pid. Never touch the live shell (`qs -c shell`).
- **No writes to the user's Google account** while testing; use `--dry-run` or a mock.

## Steps

`<name>` is your instance name (use `default` if you are the only agent).

1. Start the nested Hyprland with your name (reuses it if it is running; exits 1 if the `QSTEST` output does not appear within 5 s):

```
ENV_FILE=$(tools/nested_hyprland.sh start <name>)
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

4. Open a panel by pid. No focus step is needed: the nested window's own output is disabled, so `QSTEST` is the only monitor and panels open there:

```
source "$ENV_FILE"; qs -p <scratch>/shell ipc --pid <pid> call systemCenter toggle
```

5. Check the panel's monitor, then screenshot the headless output and read the image:

```
source "$ENV_FILE"; hyprctl layers
source "$ENV_FILE"; grim -o QSTEST $C/shot.png
```

6. Check the full log for lines from the changed files, then stop your shell. Stop your nested Hyprland when done:

```
tools/nested_hyprland.sh stop <name>
```

## Gotchas

- In `hyprctl layers`, the panel's namespace (`quickshell:<panel>`) must sit under `Monitor QSTEST:`.
- `start` disables the nested window's own output (`hl.monitor({ output = ..., disabled = true })`, from the Hyprland 0.57 monitors wiki), so no focus change is needed.
- `start` adds a live window rule per name (`dots-nested-hyprland-<name>`, class `aquamarine`) so the nested window opens straight on `special:qstest`. It stays until Hyprland reloads its config.
- The live session is found with `hyprctl instances`: the oldest instance no state dir owns. Live calls use `hyprctl -i <live signature>`.
- Every instance has its own `QSTEST` output (outputs belong to one compositor), so use the env file, not the name, to pick the output.
- The scratch profile has no user config, so some panels show defaults (no API keys, default theme).
- `qmllint` gives no usable signal here (silent on broken files). The real checks are the `qs -v` log and screenshots.
- For AI chat tests the shell starts its own opencode server. Isolate it with scratch XDG_DATA_HOME/XDG_STATE_HOME. The scratch XDG_CONFIG_HOME hides ~/.config/opencode (providers and models), so symlink it into the scratch config dir: `ln -s ~/.config/opencode $C/config/opencode`. Use it read-only; never print key contents.
