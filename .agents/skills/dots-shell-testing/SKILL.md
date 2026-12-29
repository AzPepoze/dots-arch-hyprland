---
name: dots-shell-testing
description: Test QuickShell shell changes in this dots repo safely with tools/test_shell.sh, in a hidden nested Hyprland with a headless output, never on the user's live desktop. Use before running, screenshotting or checking any change under shell/.
---

# Testing the shell without touching the live desktop

A test shell started on the live session draws over the user's screen, can run first-run scripts (welcome window, wallpaper switch) and can receive stray input. Test only inside a hidden nested Hyprland. `tools/test_shell.sh` does this for you: it starts the nested Hyprland, copies `shell/`, adds your hooks to the copy, runs the shell, and stops everything again.

## Rules

- **Never on the live session.** The script refuses (exit 1) when the nested env file points at your own display, and when the env file is missing. If it refuses, stop and report. Do not run `qs`, `grim` or `hyprctl` by hand to get around it.
- **Never hand-write a launch, hook or screenshot script.** If the harness lacks something, extend `tools/test_shell.sh`.
- **Parallel agents use their own instance name.** Pass the same `<name>` to every command. Each name has its own state dir (`$XDG_RUNTIME_DIR/dots-test-shell/<name>/`), and `stop` only stops that instance. Never stop another name's instance.
- **No input tools** (`ydotool`, `wtype`, `xdotool`) at all: they go to the user's focused window. Drive the shell with `ipc`, or with a hook that adds an IPC function to the copy.
- **Never edit the repo for test hooks.** `shell/` hot-reloads the live shell. Use `--hook`: the script adds the hook to the copy only.
- **Kill only what you started.** `stop` kills by saved pid after checking the pid's command line, never by name. Never touch the live shell (`qs -c shell`).
- **No writes to the user's Google account** while testing. The script deletes `opencode/plugins/shell-tools.ts` from the copy unless you pass `--live-tools`. Do not pass it for a test that does not need the calendar plugin.
  - That only blocks the AI's tools. The panel's own add and complete buttons still reach the real account: never trigger them; use `--dry-run` or a mock.

## Steps

`<name>` is your instance name (use `default` if you are the only agent).

1. Start the test shell. It starts the nested Hyprland, copies `shell/`, makes a scratch profile (so the welcome window and wallpaper scripts do not run), launches `qs`, and waits up to 30 s for the shell to answer. It prints the shell's log errors and warnings to stderr. Stdout stays empty:

```
tools/test_shell.sh start <name>
```

Check it worked: the last stderr line says `Test shell '<name>' ready.` Exit code 0.

Optional flags:
- `--hook <qml file>=<snippet file>`: add a snippet to a QML file in the copy (path relative to `shell/`). Repeat for more hooks.
- `--from <shell dir>`: copy another tree instead of this repo's `shell/`.
- `--live-tools`: keep the OpenCode calendar plugin (see the Google account rule).
- `--opencode-config <dir>`: use this OpenCode config folder instead of the user's own. Give it a provider that points at a local fake model to test sending messages without calling a real one.

2. Drive the shell with IPC. Use the target and function of an `IpcHandler` in the shell:

```
tools/test_shell.sh ipc <name> systemCenter toggle
```

Check it worked: the command prints nothing and exits 0. `<name>` is the instance name from step 1, `systemCenter` is the IPC target, `toggle` is the function.

3. Screenshot the headless output and read the image. Without a path it writes `shot.png` in the instance's state dir:

```
tools/test_shell.sh shot <name> <out.png>
```

Check it worked: the command prints the path it wrote. Open that image and look at it. `<out.png>` is a file path outside the repo, for example in your scratch dir.

4. Read the log. The command prints the `error` and `warn` lines of the shell's log, with ANSI codes removed. Look only for lines from the files you changed:

```
tools/test_shell.sh log <name>
```

5. Stop the shell and its nested Hyprland, and remove the state dir. Copy any screenshot out first, because `stop` deletes it:

```
tools/test_shell.sh stop <name>
```

Check it worked: exit 0, and the state dir is gone.

## Test code with a hook

Put test code in a snippet file outside the repo (for example in your scratch dir). The script inserts the snippet before the last `}` of the copied QML file, and adds `import Quickshell.Io` when the file lacks it. Example snippet, an IPC function that answers `pong`:

```
    IpcHandler {
        target: "probe"

        function ping(): string {
            return "pong"
        }
    }
```

Start with the hook on `services/Ai.qml` (the QML path is relative to `shell/`), then call it:

```
tools/test_shell.sh start <name> --hook services/Ai.qml=<snippet file>
tools/test_shell.sh ipc <name> probe ping
```

`<snippet file>` is the path to the snippet above. Check it worked: the `ipc` command prints `pong`.

If the harness cannot do what you need (another hook point, another output, a missing command), extend `tools/test_shell.sh` and document it here. Do not write a one-off script.

## Gotchas

- Many warnings are normal in the scratch profile: missing config files, a notification server that is already registered, a user avatar that is not there. Look only for lines from the changed files.
- In `hyprctl layers`, the panel's namespace (`quickshell:<panel>`) must sit under `Monitor QSTEST:`. Run it with the env file sourced: `source "$(tools/nested_hyprland.sh env <name>)"; hyprctl layers`. Check that the env path is not empty first.
- `start` disables the nested window's own output, so `QSTEST` is the only monitor and panels open there. It also adds a window rule per name (`dots-nested-hyprland-<name>`, class `aquamarine`) so the nested window opens on `special:qstest`. The rule stays until Hyprland reloads its config.
- The live session is the oldest Hyprland instance that no nested state dir owns (`hyprctl instances`). The nested script handles this; do not call `hyprctl -i` on the live signature yourself.
- Each instance has its own `QSTEST` output. The script picks the right one by name.
- The scratch profile has no user config, so some panels show defaults (no API keys, default theme).
- The `QSTEST` scale can differ from the real screen, so a panel can look clipped when it is not. Before you judge layout, give the nested output the resolution and scale of the current machine's monitor (`hyprctl monitors`, read only). They differ per machine: never reuse a value from an earlier run. Change it only with the env file sourced in a subshell.
- `qmllint` gives no usable signal here (silent on broken files). The real checks are the `log` output and screenshots.
- For AI chat tests the script starts an OpenCode server for the test shell, with its data and state in the scratch profile, and links `~/.config/opencode` into the profile. Use the linked config read-only and never print key contents.
- `stop` removes the state dir, including `shot.png`. Copy screenshots out before you stop.
