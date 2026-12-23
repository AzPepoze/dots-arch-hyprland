[Back to README](../README.md)

# end4 sources

`upstream/UPSTREAM.json` pins two upstream projects. Each pin is a commit.
`shell/` follows both of them.

We review upstream commits and port what we want. Nothing is copied over automatically.

> [!NOTE]
> Terms used here:
>
> | Term | Meaning |
> |------|---------|
> | Pin | The last upstream commit that was reviewed |
> | Map | Which upstream folder goes to which folder here |
| Primary | The source to follow on shared files |
| Secondary | A source followed for what the primary lacks |

## Sources

| Name | Upstream | Pinned | Maps to |
|------|----------|--------|---------|
| `end4-pC` | [pctrade/end4-pC](https://github.com/pctrade/end4-pC) | `fdbcc08` | `shell/` (primary). Skips `screenshots`, `tests`, `.github` and `README*`. |
| `dots-hyprland` | [end-4/dots-hyprland](https://github.com/end-4/dots-hyprland) | `cbd6bd0` | `dots/.config` to `dots/base/home/config` and `dots/.local` to `dots/base/home/local` (primary). `dots/.config/quickshell/ii` to `shell/` (secondary). |

## Two sources for shell/

- **pctrade (`end4-pC`) is primary.** Where a file exists in both, follow pctrade.
- **end-4 (`quickshell/ii`) is secondary.** Follow it for what `shell/` lacks, for example waffle.
- **Our files stay ours.** Read the upstream change and port only what you want. Do not copy a file over.
- **Removed features stay removed.** Skip upstream changes to them, for example the desktop widgets.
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

For each new commit:

1. Read the commit and its change.
2. Decide: follow it, adapt it to our code, or skip it.
3. Move the `pinned` value in `upstream/UPSTREAM.json` to the last commit you
   reviewed, whether you ported it or not.
