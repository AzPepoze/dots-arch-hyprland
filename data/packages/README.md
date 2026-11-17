# Package lists

These files list the packages the installer uses. Each file is a list.

- One package name per line.
- Lines starting with `#` and blank lines are ignored.
- Packages install with `pacman --needed`, so running twice is safe.

## Files

| File | Used for |
|------|----------|
| `common/official.txt` | Every machine |
| `common/remove.txt` | Conflicting packages to remove, after asking |
| `pc/official.txt` | Desktop PCs |
| `laptop/official.txt` | Laptops |
| `laptop/optional-diagnostics.txt` | Optional laptop measuring tools |
| `obsolete/remove.txt` | Packages this repo used before, offered for removal |
| `gpu/amd/`, `gpu/intel/`, `gpu/nvidia/` | GPU drivers, picked by detected GPU |

Each GPU folder has `official.txt` and `multilib.txt`. The 32-bit `multilib.txt`
files install only when the `multilib` repository is on.

> [!WARNING]
> The installer asks before it removes any conflicting package.

NVIDIA kernel drivers are not installed automatically. Choose them yourself.
