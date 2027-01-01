#!/usr/bin/env bash
# clean_boot_entries.sh — Remove leftover NixOS / systemd-boot entries from GRUB, /boot, and UEFI NVRAM
# while keeping GRUB and Windows Boot Manager intact.
#
# Usage:
#   bash tools/clean_boot_entries.sh --dry-run   # Preview only, no changes
#   bash tools/clean_boot_entries.sh             # Interactive cleanup (asks before applying)
#   bash tools/clean_boot_entries.sh --yes       # Non-interactive cleanup

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../lib/init.sh"

DRY_RUN=0
ASSUME_YES=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run|-n)
            DRY_RUN=1; shift ;;
        --yes|-y)
            ASSUME_YES=1; shift ;;
        -h|--help)
            echo "Usage: $(basename "$0") [--dry-run] [--yes]"
            exit 0 ;;
        *)
            _log ERROR "Unknown option: $1"
            exit 1 ;;
    esac
done

_header "Clean Leftover Boot Entries (NixOS / systemd-boot)"

CUSTOM_GRUB="/etc/grub.d/40_custom"
GRUB_CFG="/boot/grub/grub.cfg"

# Discover planned removals
REMOVE_GRUB_NIXOS=0
if [[ -f "$CUSTOM_GRUB" ]] && grep -qE "^menuentry ['\"]NixOS" "$CUSTOM_GRUB"; then
    REMOVE_GRUB_NIXOS=1
fi

REMOVE_PATHS=()
[[ -d /boot/EFI/nixos ]] && REMOVE_PATHS+=("/boot/EFI/nixos")
if [[ -d /boot/loader ]] && compgen -G "/boot/loader/entries/nixos-*.conf" >/dev/null; then
    REMOVE_PATHS+=("/boot/loader")
fi
if [[ -d /boot/EFI/systemd ]]; then
    if [[ -f /boot/EFI/BOOT/BOOTX64.EFI && -f /boot/EFI/systemd/systemd-bootx64.efi ]] \
        && cmp -s /boot/EFI/BOOT/BOOTX64.EFI /boot/EFI/systemd/systemd-bootx64.efi; then
        REMOVE_PATHS+=("/boot/EFI/BOOT")
    fi
    REMOVE_PATHS+=("/boot/EFI/systemd")
fi

# Discover stale UEFI NVRAM entries (only NixOS/systemd-boot and duplicate ESP UEFI OS entries)
EFI_DELETE_NUMS=()
EFI_DELETE_DESC=()
if command -v efibootmgr >/dev/null 2>&1; then
    while IFS= read -r line; do
        [[ "$line" =~ ^Boot([0-9A-Fa-f]{4})\*?[[:space:]]+([^$'\t']+) ]] || continue
        num="${BASH_REMATCH[1]}"
        desc="${BASH_REMATCH[2]}"
        # Never touch GRUB or Windows Boot Manager or removable USB entries
        if [[ "$line" == *"GRUBX64.EFI"* || "$line" == *"BOOTMGFW.EFI"* || "$line" == *"USB("* ]]; then
            continue
        fi
        # Remove systemd-boot (Linux Boot Manager) when /boot/EFI/systemd is being removed
        if [[ "$line" == *"SYSTEMD-BOOTX64.EFI"* ]] && [[ -d /boot/EFI/systemd ]]; then
            EFI_DELETE_NUMS+=("$num")
            EFI_DELETE_DESC+=("Boot${num}: ${desc} (systemd-boot leftover)")
            continue
        fi
        # Remove duplicate "UEFI OS" entries pointing at /EFI/BOOT/BOOTX64.EFI when that copy is systemd-boot
        if [[ "$desc" == "UEFI OS" && "$line" == *"\\EFI\\BOOT\\BOOTX64.EFI"* ]] \
            && printf '%s\n' "${REMOVE_PATHS[@]+"${REMOVE_PATHS[@]}"}" | grep -qx "/boot/EFI/BOOT"; then
            EFI_DELETE_NUMS+=("$num")
            EFI_DELETE_DESC+=("Boot${num}: ${desc} (duplicate systemd-boot fallback)")
        fi
    done < <(efibootmgr -v 2>/dev/null || true)
fi

if [[ $REMOVE_GRUB_NIXOS -eq 0 && ${#REMOVE_PATHS[@]} -eq 0 && ${#EFI_DELETE_NUMS[@]} -eq 0 ]]; then
    _log SUCCESS "No leftover NixOS/systemd-boot entries found. Boot menu is already clean!"
    exit 0
fi

_log INFO "Planned removals (GRUB and Windows Boot Manager will NOT be touched):"
if [[ $REMOVE_GRUB_NIXOS -eq 1 ]]; then
    echo "  - GRUB custom entry: 'NixOS (Boot Manager)' in $CUSTOM_GRUB (backed up first)"
fi
for p in "${REMOVE_PATHS[@]+"${REMOVE_PATHS[@]}"}"; do
    echo "  - ESP path: $p"
done
for d in "${EFI_DELETE_DESC[@]+"${EFI_DELETE_DESC[@]}"}"; do
    echo "  - UEFI NVRAM: $d"
done
echo ""

if [[ $DRY_RUN -eq 1 ]]; then
    _log INFO "Dry run complete. No changes were made."
    exit 0
fi

if [[ $ASSUME_YES -eq 0 ]]; then
    read -r -p "Proceed with cleanup? (y/N) " confirm
    if [[ ! "$confirm" =~ ^[yY]([eE][sS])?$ ]]; then
        echo "Cancelled. No changes were made."
        exit 0
    fi
fi

if ! sudo -v; then
    _log ERROR "Administrator authentication is required."
    exit 1
fi

# 1. Remove NixOS menuentry block from /etc/grub.d/40_custom
if [[ $REMOVE_GRUB_NIXOS -eq 1 ]]; then
    backup="${CUSTOM_GRUB}.bak.$(date +%Y%m%d%H%M%S)"
    sudo cp -a "$CUSTOM_GRUB" "$backup"
    _log INFO "Backed up $CUSTOM_GRUB -> $backup"
    sudo python3 - "$CUSTOM_GRUB" <<'PY'
import sys

path = sys.argv[1]
with open(path, "r", encoding="utf-8") as f:
    lines = f.readlines()

out = []
skip = False
depth = 0
for line in lines:
    stripped = line.strip()
    if not skip and stripped.startswith(("menuentry 'NixOS", 'menuentry "NixOS')):
        skip = True
        depth = line.count("{") - line.count("}")
        if depth <= 0 and "{" in line:
            skip = False
        continue
    if skip:
        depth += line.count("{") - line.count("}")
        if depth <= 0:
            skip = False
        continue
    out.append(line)

with open(path, "w", encoding="utf-8") as f:
    f.writelines(out)
PY
    _log SUCCESS "Removed NixOS entry from $CUSTOM_GRUB"
fi

# 2. Remove stale UEFI NVRAM entries first (while paths are still easy to inspect)
for num in "${EFI_DELETE_NUMS[@]+"${EFI_DELETE_NUMS[@]}"}"; do
    if sudo efibootmgr -b "$num" -B >/dev/null; then
        _log SUCCESS "Removed UEFI entry Boot${num}"
    else
        _log WARN "Could not remove UEFI entry Boot${num}"
    fi
done

# 3. Remove stale ESP paths
for p in "${REMOVE_PATHS[@]+"${REMOVE_PATHS[@]}"}"; do
    sudo rm -rf "$p"
    _log SUCCESS "Removed $p"
done

# 4. Regenerate GRUB config
if [[ $REMOVE_GRUB_NIXOS -eq 1 ]] && command -v grub-mkconfig >/dev/null 2>&1; then
    _log INFO "Regenerating $GRUB_CFG..."
    sudo grub-mkconfig -o "$GRUB_CFG"
fi

_log SUCCESS "Cleanup complete! Current GRUB entries:"
sudo grep -E "^(menuentry |submenu )" "$GRUB_CFG" || true
echo ""
_log INFO "Current UEFI boot entries:"
efibootmgr 2>/dev/null || true
