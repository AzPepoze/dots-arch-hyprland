[Back to README](../README.md)

# end4 sources

`upstream/UPSTREAM.json` pins two upstream projects. Each pin is a commit.

> [!NOTE]
> Terms used here:
>
> | Term | Meaning |
> |------|---------|
> | Pin | The commit this repo was last synced to |
> | Map | Which upstream folder goes to which folder here |

## Sources

| Name | Upstream | Pinned | Maps to |
|------|----------|--------|---------|
| `end4-pC` | [pctrade/end4-pC](https://github.com/pctrade/end4-pC) | `fdbcc08` | `shell/`. Skips `screenshots`, `tests`, `.github` and `README*`. |
| `dots-hyprland` | [end-4/dots-hyprland](https://github.com/end-4/dots-hyprland) | `21733c3` | `dots/.config` to `dots/base/home/config`, `dots/.local` to `dots/base/home/local`. Skips `dots/.config/quickshell`. |

## Update notice

The TUI checks each upstream with `git ls-remote`, cached for 6 hours. When an
upstream has new commits, the home screen shows `Updates: <names>`.

## List updates

Pick **Maintain**, then **List end4 updates** in the TUI. Or run:

```bash
bash tools/update_end4.sh   # list new upstream commits, change nothing
```

Each update is reviewed by hand. Merge the change you want, then move the
`pinned` value in `upstream/UPSTREAM.json` to the commit you reviewed.
