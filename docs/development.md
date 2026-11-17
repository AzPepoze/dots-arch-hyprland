[Back to README](../README.md)

# Development

This page shows how to extend the repo. Read [layout](layout.md) first.

## Add a menu entry

Menu entries are rows in the `Entries` list in `tui/internal/menu/entries.go`.
Each entry is one `Entry` value. See [TUI](tui.md) for the screens.

| Field | Type | What it does |
|-------|------|--------------|
| `Group` | text | The tab: `groupSetup`, `groupMaintain`, `groupHardware` or `groupExtras`. |
| `Title` | text | The name in the list. Find matches on it. |
| `Summary` | text | One line under the list. Also shown in the Confirm dialog. |
| `Script` | text | Script to run with `bash`. Use `r.Tool("...")`. |
| `Command` | text | Program to run instead of a script, such as `fastfetch`. |
| `Args` | list | Extra arguments for `Script`. |
| `Sudo` | yes or no | Runs the script with `sudo bash`. |
| `Effect` | `EffectNone`, `EffectSystem` or `EffectReboot` | Says what the entry changes. Shown in the list and the Confirm dialog. |
| `Confirm` | yes or no | Asks before the entry runs. |
| `Opens` | `opensInstaller`, `opensSettings` or empty | Opens that screen instead of running a command. |

1. Add the entry to the `Entries` list.
2. Put the script under `tools/`, such as `tools/utils/` or `tools/configs/`.
3. Set `Confirm: true` if the entry changes the system.
4. Raise `wantEntries` in `tui/internal/menu/entries_test.go` by one.
5. Run the tests: `cd tui && go test ./...`

> [!NOTE]
> The test `TestEntryScriptsExist` checks that every `Script` path exists.
> Add the script before you run the tests.

## Add a lib helper

Helpers live in `lib/` and `tools/utils/load_helpers.sh`.

1. Put the function in the file that matches its job.
2. Name it with a verb, such as `install_paru_package`.
3. Log with `_log LEVEL "message"` (see `lib/log.sh`).
4. Scripts get helpers by `source "$SCRIPT_DIR/../lib/init.sh"`.

## Add an install module

1. Create `install/08-<name>.sh` with the same header as the others:

   ```bash
   #!/bin/bash

   SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
   source "$SCRIPT_DIR/../lib/init.sh"
   ```

2. Add a `# Group:` line and one function per item.
3. Add each item to `getInstallItems` in `tui/internal/installer/items.go`, with a `Func` name that matches the function.
4. Run `go test ./...` in `tui/`.

> [!WARNING]
> Install functions change the system. Test them on a spare machine or a VM first.
