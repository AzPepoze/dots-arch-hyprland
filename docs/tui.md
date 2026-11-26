[Back to README](../README.md)

# TUI

The TUI is a menu you use in the terminal. It runs the setup scripts, the
package installer and the settings screen, so you do not need to type script
paths. Move with the up and down arrow keys, press `enter` to pick a group, then `enter` again to open an item. Press `esc` to go back.

## Start it

`main.sh` pulls the repo, builds the app into `tui/tui-app`, and starts it.
Any argument you pass to `main.sh` goes to the app.

| Command | Opens |
|---------|-------|
| `./main.sh` | Home |
| `./main.sh install` | Setup wizard for the package installer |
| `./main.sh config` | Settings |
| `tui/tui-app` | Home (run after the app is built) |
| `tui/tui-app install` | Setup wizard |
| `tui/tui-app config` | Settings |

> [!NOTE]
> Any other argument prints the usage line and exits.

## Screens

| Screen | What it does |
|--------|--------------|
| Home | Shows a short system summary at the top (from fastfetch, when it is installed). Lists four groups: Setup, Maintain, Hardware and Extras. Select a group to show its items on the right, with what the selected item does. |

When an upstream has new commits, the home screen shows `Updates: <names>`. Pick the Maintain entry "List end4 updates" to see the new commits. It changes nothing.
| Setup wizard | Asks three questions: hardware, GPU and use case. The last step opens the package list. |
| Choose packages | Lists every package by category. You tick the ones to install. |
| Review | Lists the packages you picked. `enter` runs the install. |
| Result | Shows whether a command finished or failed, and how long it took. |
| Settings | Changes the theme color and the hardware model. Can save and reload the dotfiles. |
| Confirm dialog | Asks `Run "..."?` before a risky item runs. |
| Help overlay | Lists the keys of the current screen. |

## Keys

### Home

The home screen has two steps. First pick a group, then pick an item in it.

| Key | Action |
|-----|--------|
| `up/down` or `k/j` | Move between groups, or between items once a group is open |
| `enter` | Select the group (opens its items), or open the item |
| `esc` | Go back from the items to the groups |
| `/` | Find an item by its title, across all groups |
| `q` | Quit |

While you find, type to filter, `backspace` deletes, `up/down` moves,
`enter` keeps the filter, and `esc` clears it and goes back to the groups.

These items show a Confirm dialog before they run:

- Apply dotfiles
- Update system
- Update system, full
- Clean up system
- Reset QuickShell settings
- Drives (auto-mount)
- Boot entry (reboots)
- Auto login

> [!NOTE]
> The Confirm dialog appears before risky items. Press `y` or `enter` to run,
> or `n`, `esc` or `b` to cancel.

### Setup wizard

| Key | Action |
|-----|--------|
| `up/down` or `k/j` | Move |
| `enter` or `space` | Choose the option and go to the next step |
| `b` | Go back one step |
| `q` or `esc` | Quit |

On the last step, `enter` opens the package list and `b` goes back.

### Choose packages

| Key | Action |
|-----|--------|
| `up/down` or `k/j` | Move between packages |
| `left/right` or `h/l` or `tab` | Change category |
| `space` | Tick or untick the package |
| `a` | Select all |
| `n` | Select none |
| `e` | Select the essential packages |
| `o` | Select the essential and laptop packages |
| `enter` | Go to Review |
| `esc` or `b` | Go back |

### Review

| Key | Action |
|-----|--------|
| `enter` | Install the selected packages |
| `b` or `esc` | Go back |

> [!WARNING]
> Install packages changes your system. It runs with `sudo`. Check the list on
> the Review screen before you press `enter`.

### Settings

| Key | Action |
|-----|--------|
| `up/down` or `k/j` | Move |
| `space` or `enter` | Change the row, or run Save and reload or Back |
| `left/right` or `h/l` | Change the hardware model (model row only) |
| `esc` or `b` | Go back. Asks first when you have unsaved changes. |
| `q` | Quit. Asks first when you have unsaved changes. |

| Row | What it does |
|-----|--------------|
| Replace QuickShell color with Catppuccin | Turns the color replacement on or off |
| Hardware model | Picks the folder under `dots/` for this machine |
| Save and reload dotfiles | Saves `config.json` and runs the dotfile load |
| Back | Goes back |

When you have unsaved changes, the discard prompt asks: `y` discards the
changes, and `n` or `esc` keeps editing.

### Result

| Key | Action |
|-----|--------|
| `enter` | Go back |
| `r` | Run the command again |

### Any screen

| Key | Action |
|-----|--------|
| `?` | Open the help overlay. Press `?` or `esc` to close it. |
| `ctrl+c` | Quit the app |

## Messages

- A short message appears at the top. It is green when it works and red when it fails. It disappears after 3 seconds.
- The Result screen shows `finished in` with the time when the command works.
- The Result screen shows an error line when the command fails.

## Colors

The colors come from Catppuccin. The app uses Mocha on dark terminals and
Latte on light terminals.

| Token | Mocha (dark) | Latte (light) | Meaning |
|-------|--------------|---------------|---------|
| Text | `#CDD6F4` | `#4C4F69` | Normal text |
| Muted | `#9399B2` | `#5C5F77` | Help text, key labels and hints |
| Electro | `#CBA6F7` | `#8839EF` | Focus: the selected row and the app name |
| Ok | `#A6E3A1` | `#40A02B` | Success and the Save row |
| Warn | `#F9E2AF` | `#DF8E1D` | Warning: the change affects your system |
| Danger | `#F38BA8` | `#D20F39` | Failure: an error or a failed save |

## Small terminals

The app needs at least 60 columns and 18 rows. Below that size, it shows
`Resize the terminal to at least 60x18`.
