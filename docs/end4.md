[Back to README](../README.md)

# end4 sources

`upstream/UPSTREAM.json` pins two upstream projects. Each pin is a commit.
`shell/` takes files from both of them.

> [!NOTE]
> Terms used here:
>
> | Term | Meaning |
> |------|---------|
> | Pin | The commit this repo was last synced to |
> | Map | Which upstream folder goes to which folder here |
| Primary | The source that wins on shared files |
| Secondary | A source that only adds files the primary lacks |

## Sources

| Name | Upstream | Pinned | Maps to |
|------|----------|--------|---------|
| `end4-pC` | [pctrade/end4-pC](https://github.com/pctrade/end4-pC) | `fdbcc08` | `shell/` (primary). Skips `screenshots`, `tests`, `.github` and `README*`. |
| `dots-hyprland` | [end-4/dots-hyprland](https://github.com/end-4/dots-hyprland) | `cbd6bd0` | `dots/.config` to `dots/base/home/config` and `dots/.local` to `dots/base/home/local` (primary). `dots/.config/quickshell/ii` to `shell/` (secondary). |

## Two sources for shell/

- **pctrade (`end4-pC`) is primary.** Its shell is kept. Where a file exists in both, the pctrade version wins.
- **end-4 (`quickshell/ii`) is secondary.** Take its files only when `shell/` lacks them, for example waffle.
- **Shared files are reviewed by hand.** If end-4 changed a file that `shell/` already has, read the change and port only what you want. Do not copy the file over.
- **No shared history.** pctrade re-initialised its git history, so the two projects share no commits. Compare by file path, not by commit.

The `dots-hyprland` pin covers both its dotfiles and `quickshell/ii`. Moving that pin moves both.

## Update notice

The TUI checks each upstream with `git ls-remote`, cached for 6 hours. When an
upstream has new commits, the home screen shows `Updates: <names>`.

## List updates

Pick **Maintain**, then **List end4 updates** in the TUI. Or run:

```bash
bash tools/update_end4.sh   # list new upstream commits, change nothing
```

For a secondary entry, the list also marks each changed file `NEW` (`shell/` lacks it) or `SKIP (primary owns)`.

Each update is reviewed by hand. Merge the change you want, then move the
`pinned` value in `upstream/UPSTREAM.json` to the commit you reviewed.
