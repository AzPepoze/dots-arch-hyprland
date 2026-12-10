# AGENTS.md — working on this repo

Dotfiles repo for Arch + Hyprland. Read `README.md` and `docs/` first.

## Ref (upstream) repos — exactly 2

| Ref repo | Maps to here |
|---|---|
| `pctrade/end4-pC` | `shell/` (QuickShell UI) |
| `end-4/dots-hyprland` | `dots/base/home/` (non-shell configs; its `quickshell/` is excluded) |

Source of truth for pins and path maps: `upstream/UPSTREAM.json`.
Do not copy pinned hashes into docs or this file — they go stale.
This repo's own remote is `origin` (AzPepoze/dots-arch-hyprland).

## Before updating the repo from a ref repo

1. Read `docs/end4.md`, `docs/layout.md`, `docs/quickshell.md`.
2. Run `bash tools/update_end4.sh` — it only LISTS new commits, applies nothing.
3. Check `git status` — commit or set aside any uncommitted work first.

## Applying an upstream update (manual, per docs/end4.md)

1. Review each new commit by hand.
2. Copy only the mapped paths (see UPSTREAM.json `map`/`exclude`).
3. Adapt paths: upstream `quickshell/ii/...` becomes `shell/...` here
   (e.g. `~/.config/quickshell/shell/scripts/images/...`).
4. Move `pinned` in `UPSTREAM.json` to the reviewed commit; update the
   short pin in `docs/end4.md` too.
5. Verify (below), commit, push.

## Rules that bite

- `shell/` local changes are plain commits, not patches.
  Only patch toggle: Hyprland shadow `render_power` (`patch_hypr_shadow_render_power`).
- `load_configs.sh` preserves live `~/.config/illogical-impulse/config.json`
  and `pinned.json` when they differ from the repo (backup in
  `~/.local/state/dots-config-backups/`). Overwrite only on first install
  (no live file) or with `--force-config` / `--full`.
- Local-only Hyprland settings go in `dots/.../hypr/custom/`.
  `hyprland/*` is upstream-owned — a sync overwrites it.
- Keep `require("hyprland.shellOverrides.main")` commented out in the
  deployed `~/.config/hypr/hyprland.lua` (docs/quickshell.md).
- `~/.config/quickshell/shell` is a symlink to `shell/` — shell edits are
  live on reload, no deploy step. Dotfile changes deploy only via
  `tools/load_configs.sh`.

## Verify after an update

- `bash tools/update_end4.sh` → both refs "up to date"
- `bash -n` on changed shell scripts; `luac -p` on changed lua;
  `python3 -m py_compile` on changed python
- `git status` clean
