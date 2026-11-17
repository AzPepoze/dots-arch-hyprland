[Back to README](../README.md)

# Development

This page shows how to extend the repo. Read [layout](layout.md) first.

## Add a menu item

Menu items are in `tui/internal/menu/entries.go`.

1. Add an entry to `mainOptions` or `utilOptions`:

   ```go
   {Text: "My new tool", Script: r.Tool("utils/my_tool.sh")},
   ```

2. Put the script in `tools/utils/` (or `tools/configs/` for setup steps).
3. Use `Sudo: true` if the script needs root.
4. Run the tests: `cd tui && go test ./...`
5. Run `bash main.sh` and check the new item.

Use `IsHeader: true` for a group title in a menu.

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
