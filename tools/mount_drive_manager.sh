#!/bin/bash

# This script manages auto-mounting drives using /etc/fstab.

#-------------------------------------------------------
# Configuration
#-------------------------------------------------------
FSTAB_FILE="/etc/fstab"
FSTAB_BACKUP_DIR="/var/backups" # Standard backup location
FSTAB_BACKUP_KEEP=5 # Newest backups to keep
FSTAB_MANAGED_TAG="# MANAGED_BY_AUTO_MOUNT_SCRIPT" # Tag to identify entries added by this script
SERVICE_NAME="ntfs-mount-fix.service"
SERVICE_PATH="/etc/systemd/system/$SERVICE_NAME"

# Run privileged commands directly when this script is already root (the
# systemd repair service does that); otherwise use sudo as before.
if [[ ${EUID:-$(id -u)} -eq 0 ]]; then
    SUDO=()
else
    SUDO=(sudo)
fi

#-------------------------------------------------------
# Helper Functions
#-------------------------------------------------------

# Prints fstab lines that carry the managed tag (commented lines are skipped).
_managed_fstab_lines() {
    grep -v '^#' "$FSTAB_FILE" | grep -F "$FSTAB_MANAGED_TAG"
}

_has_managed_entries() {
    _managed_fstab_lines | grep -q .
}

_fstab_is_valid() {
    "${SUDO[@]}" findmnt --verify --tab-file "$FSTAB_FILE" >/dev/null 2>&1
}

# Lists backup files, newest first.
_backup_list() {
    ls -1t "$FSTAB_BACKUP_DIR"/fstab.bak-* 2>/dev/null
}

_prune_old_backups() {
    _backup_list | tail -n +$((FSTAB_BACKUP_KEEP + 1)) | while read -r old_backup; do
        "${SUDO[@]}" rm -f "$old_backup" 2>/dev/null
    done
    return 0
}

_backup_fstab() {
    echo ">> Creating a backup of $FSTAB_FILE..."
    "${SUDO[@]}" mkdir -p "$FSTAB_BACKUP_DIR"
    if ! "${SUDO[@]}" cp "$FSTAB_FILE" "$FSTAB_BACKUP_DIR/fstab.bak-$(date +%Y%m%d_%H%M%S)"; then
        echo "ERROR: Failed to create fstab backup." >&2
        return 1
    fi
    _prune_old_backups
    echo "OK: Backup created at $FSTAB_BACKUP_DIR."
    return 0
}

_restore_latest_backup() {
    local latest_backup
    latest_backup=$(_backup_list | head -n 1)
    if [[ -z "$latest_backup" ]]; then
        echo "ERROR: No fstab backup found in $FSTAB_BACKUP_DIR to restore." >&2
        return 1
    fi
    echo ">> Restoring $FSTAB_FILE from $latest_backup..."
    "${SUDO[@]}" cp "$latest_backup" "$FSTAB_FILE"
}

declare -a AVAILABLE_PARTITIONS=()

_load_available_partitions() {
    AVAILABLE_PARTITIONS=()
    local line NAME UUID FSTYPE SIZE MOUNTPOINT TYPE

    # -P prints KEY="value" pairs, so empty fields (e.g. a partition without
    # a UUID) do not shift the remaining columns the way plain -o output does.
    while IFS= read -r line; do
        eval "$line"

        [[ "$TYPE" == "part" ]] || continue
        [[ -n "$UUID" ]] || continue
        [[ "$FSTYPE" == "swap" ]] && continue
        [[ "$MOUNTPOINT" == "/" || "$MOUNTPOINT" == "/boot" || "$MOUNTPOINT" == "/boot/efi" ]] && continue

        AVAILABLE_PARTITIONS+=("$line")
    done < <(lsblk -P -o NAME,UUID,FSTYPE,SIZE,MOUNTPOINT,TYPE)
}

_list_available_partitions() {
    _load_available_partitions

    echo ">> Listing available partitions (excluding boot, swap, and already mounted system partitions):"
    echo "---------------------------------------------------------------------------------------------------"
    echo "IDX | DEVICE | UUID | FSTYPE | SIZE | MOUNTPOINT"
    echo "---------------------------------------------------------------------------------------------------"

    local i=0 line NAME UUID FSTYPE SIZE MOUNTPOINT TYPE
    for line in "${AVAILABLE_PARTITIONS[@]}"; do
        eval "$line"
        i=$((i + 1))
        printf '%-3s | /dev/%-10s | %-36s | %-6s | %-6s | %s\n' \
            "$i" "$NAME" "$UUID" "$FSTYPE" "$SIZE" "$MOUNTPOINT"
    done

    echo "---------------------------------------------------------------------------------------------------"
}

_get_partition_details() {
    local index=$1
    local line NAME UUID FSTYPE SIZE MOUNTPOINT TYPE

    _load_available_partitions

    if ! [[ "$index" =~ ^[0-9]+$ ]] || (( index < 1 || index > ${#AVAILABLE_PARTITIONS[@]} )); then
        echo "ERROR: Invalid partition index." >&2
        return 1
    fi

    line="${AVAILABLE_PARTITIONS[$((index - 1))]}"
    eval "$line"

    echo "DEVICE=$NAME"
    echo "UUID=$UUID"
    echo "FSTYPE=$FSTYPE"
    echo "SIZE=$SIZE"
    echo "MOUNTPOINT=$MOUNTPOINT"
    echo "TYPE=$TYPE"
}

#-------------------------------------------------------
# Core Functions
#-------------------------------------------------------

_check_and_fix_ntfs() {
    local device="/dev/$1"
    local fstype="$2"

    if [[ "$fstype" == "ntfs" || "$fstype" == "ntfs-3g" || "$fstype" == "ntfs3" ]]; then
        echo ">> Checking NTFS partition $device for issues..."
        if "${SUDO[@]}" ntfsfix -d "$device" > /dev/null 2>&1; then
            echo "OK: $device was successfully processed by ntfsfix."
            return 0
        else
            echo "WARNING: ntfsfix failed for $device. It might require manual intervention or chkdsk in Windows." >&2
            return 1
        fi
    fi
    return 0
}

# Prints the device names of managed NTFS entries that are not mounted.
_unmounted_ntfs_devices() {
    _managed_fstab_lines | grep -E "ntfs" | while read -r line; do
        local uuid mount_point dev_path
        uuid=$(echo "$line" | grep -oP 'UUID=\K[a-fA-F0-9-]+')
        mount_point=$(echo "$line" | awk '{print $2}')
        if ! mountpoint -q "$mount_point"; then
            dev_path=$(blkid -U "$uuid" 2>/dev/null)
            if [ -n "$dev_path" ]; then
                basename "$dev_path"
            fi
        fi
    done
}

_apply_mounts() {
    local mount_args=(-a)
    if [[ -n "${MOUNT_TYPE:-}" ]]; then
        mount_args+=(-t "$MOUNT_TYPE")
    fi

    local mount_label="mount"
    if (( ${#SUDO[@]} > 0 )); then
        mount_label="${SUDO[*]} mount"
    fi

    echo ">> Running '$mount_label ${mount_args[*]}' to apply all changes..."
    if "${SUDO[@]}" mount "${mount_args[@]}"; then
        echo "OK: All partitions mounted successfully."
        return 0
    fi

    echo "WARNING: '$mount_label ${mount_args[*]}' failed. Attempting to identify and fix NTFS issues..." >&2

    local unmounted_ntfs
    unmounted_ntfs=$(_unmounted_ntfs_devices)

    if [ -z "$unmounted_ntfs" ]; then
        echo "ERROR: '$mount_label ${mount_args[*]}' failed, but no unmounted managed NTFS partitions were found to fix." >&2
        return 1
    fi

    for dev in $unmounted_ntfs; do
        echo ">> Found unmounted NTFS partition: /dev/$dev"
        _check_and_fix_ntfs "$dev" "ntfs3"
    done

    echo ">> Retrying '$mount_label ${mount_args[*]}' after fixes..."
    if "${SUDO[@]}" mount "${mount_args[@]}"; then
        echo "OK: All partitions mounted successfully after fixes."
        return 0
    fi

    echo "ERROR: '$mount_label ${mount_args[*]}' still fails. Manual inspection required." >&2
    return 1
}

add_fstab_entry() {
    echo ">> Adding an entry to $FSTAB_FILE..."
    if ! _backup_fstab; then
        return 1
    fi

    _list_available_partitions
    read -p "Enter the index(es) of the partition(s) to add (space-separated): " -a part_indices

    for part_index in "${part_indices[@]}"; do
        echo "Processing partition index: $part_index"
        eval "$(_get_partition_details "$part_index")"

        if [ -z "$UUID" ]; then
            echo "ERROR: Could not get partition details for index $part_index. Skipping this partition." >&2
            continue
        fi

        # Do not append the same disk twice (was the cause of the broken fstab).
        if grep -qE "^UUID=${UUID}[[:space:]]" "$FSTAB_FILE"; then
            echo "INFO: UUID=$UUID is already present in $FSTAB_FILE. Skipping this partition."
            continue
        fi

        echo "Selected Partition: /dev/$DEVICE (UUID: $UUID, FSTYPE: $FSTYPE)"

        # Pre-fix NTFS before adding it if it has issues
        _check_and_fix_ntfs "$DEVICE" "$FSTYPE"

        local default_mount_point="/mnt/$DEVICE"
        if [ -n "$FSTYPE" ]; then
            # If filesystem type is known, try to make a more descriptive mount point
            local label=$(lsblk -n -o LABEL "/dev/$DEVICE" | xargs)
            if [ -n "$label" ]; then
                default_mount_point="/mnt/$(echo "$label" | sed 's/[^a-zA-Z0-9_.-]/_/g')"
            else
                default_mount_point="/mnt/$UUID"
            fi
        fi

        read -p "Enter desired mount point for /dev/$DEVICE (e.g., /mnt/data, default: $default_mount_point): " mount_point
        mount_point="${mount_point:-$default_mount_point}"

        # A different disk already using this mount point would also break boot.
        if awk -v mp="$mount_point" '$1 !~ /^#/ && $2 == mp { found = 1 } END { exit !found }' "$FSTAB_FILE"; then
            echo "ERROR: Mount point $mount_point is already used in $FSTAB_FILE. Skipping this partition." >&2
            continue
        fi

        # Ensure mount point exists
        if [ ! -d "$mount_point" ]; then
            echo ">> Mount point '$mount_point' does not exist. Creating it..."
            if ! "${SUDO[@]}" mkdir -p "$mount_point"; then
                echo "ERROR: Failed to create mount point $mount_point. Skipping this partition." >&2
                continue
            fi
            "${SUDO[@]}" chown "$USER:$USER" "$mount_point" # Give ownership to the current user
        fi

        local mount_options="defaults,nofail"
        local dump_pass="0 2"

        if [[ "$FSTYPE" == "ntfs" || "$FSTYPE" == "ntfs-3g" || "$FSTYPE" == "lowntfs-3g" ]]; then
            FSTYPE="ntfs3"
            # Use current user's UID/GID, or fallback to 1000 if not detectable
            local current_uid=${SUDO_UID:-$(id -u)}
            local current_gid=${SUDO_GID:-$(id -g)}
            # No 'user' option: it is unnecessary for boot mounts and lets any
            # local user unmount the disk (it also adds nosuid,nodev).
            mount_options="force,uid=${current_uid},gid=${current_gid},rw,exec,nofail,umask=000"
            dump_pass="0 0"
        fi

        local fstab_entry="UUID=$UUID $mount_point $FSTYPE $mount_options $dump_pass $FSTAB_MANAGED_TAG"

        echo ">> Appending the following entry to $FSTAB_FILE:"
        echo "$fstab_entry"
        if echo "$fstab_entry" | "${SUDO[@]}" tee -a "$FSTAB_FILE" > /dev/null; then
            echo "OK: Entry added to $FSTAB_FILE for /dev/$DEVICE."
        else
            echo "ERROR: Failed to add entry to $FSTAB_FILE for /dev/$DEVICE. Skipping this partition." >&2
        fi
        echo # Add a newline for better readability between partitions
    done

    if ! _fstab_is_valid; then
        echo "ERROR: fstab is invalid after the change. Restoring the newest backup." >&2
        _restore_latest_backup
        return 1
    fi

    _apply_mounts
    return 0
}

remove_fstab_entry() {
    echo ">> Removing an entry from $FSTAB_FILE..."
    if ! _backup_fstab; then
        return 1
    fi

    if ! _has_managed_entries; then
        echo "INFO: No entries managed by this script found in $FSTAB_FILE."
        return 0
    fi

    echo ">> Current managed entries in $FSTAB_FILE:"
    _managed_fstab_lines | nl -ba -w2 -s' '

    read -p "Enter the line number of the entry to remove (from the list above): " line_num

    if ! [[ "$line_num" =~ ^[0-9]+$ ]]; then
        echo "ERROR: Invalid line number. Aborting." >&2
        return 1
    fi

    # Extract the UUID of the selected line
    local uuid_to_remove
    uuid_to_remove=$(_managed_fstab_lines | sed -n "${line_num}p" | grep -oP 'UUID=\K[a-fA-F0-9-]+')

    if [ -z "$uuid_to_remove" ]; then
        echo "ERROR: Could not find UUID for the selected line. Aborting." >&2
        return 1
    fi

    # Unmount the partition before removing from fstab
    local mount_point_to_unmount
    mount_point_to_unmount=$(_managed_fstab_lines | grep "UUID=$uuid_to_remove" | awk '{print $2}')
    if [ -n "$mount_point_to_unmount" ]; then
        echo ">> Attempting to unmount $mount_point_to_unmount..."
        if "${SUDO[@]}" umount "$mount_point_to_unmount" 2>/dev/null; then
            echo "OK: Unmounted $mount_point_to_unmount."
        else
            echo "WARNING: Failed to unmount $mount_point_to_unmount (it might not have been mounted). Continuing with fstab removal." >&2
        fi
    fi

    echo ">> Removing line $line_num from $FSTAB_FILE that contains UUID=$uuid_to_remove..."
    if ! "${SUDO[@]}" sed -i.bak -e "/^[^#].*UUID=$uuid_to_remove.*$FSTAB_MANAGED_TAG/d" "$FSTAB_FILE"; then
        echo "ERROR: Failed to remove entry from $FSTAB_FILE." >&2
        return 1
    fi

    if ! _fstab_is_valid; then
        echo "ERROR: fstab is invalid after the removal. Restoring $FSTAB_FILE.bak." >&2
        "${SUDO[@]}" mv "$FSTAB_FILE.bak" "$FSTAB_FILE"
        return 1
    fi

    echo "OK: Entry removed from $FSTAB_FILE."
    return 0
}

view_managed_fstab_entries() {
    echo ">> Entries in $FSTAB_FILE managed by this script:"
    if ! _has_managed_entries; then
        echo "INFO: No entries managed by this script found in $FSTAB_FILE."
        return 0
    fi
    _managed_fstab_lines | nl -ba -w2 -s' '
}

_setup_auto_fix_service() {
    echo ">> Setting up auto-fix service..."
    local script_path
    script_path=$(realpath "$0")

    local service_content="[Unit]
Description=Auto-fix and mount managed NTFS partitions
After=local-fs.target

[Service]
Type=oneshot
Environment=MOUNT_TYPE=ntfs3
ExecStart=$script_path --repair
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target"

    echo "$service_content" | "${SUDO[@]}" tee "$SERVICE_PATH" > /dev/null
    "${SUDO[@]}" systemctl daemon-reload
    "${SUDO[@]}" systemctl enable "$SERVICE_NAME"
    echo "OK: Auto-fix service enabled and created at $SERVICE_PATH."
}

_remove_auto_fix_service() {
    echo ">> Removing auto-fix service..."
    if [ -f "$SERVICE_PATH" ]; then
        "${SUDO[@]}" systemctl disable "$SERVICE_NAME"
        "${SUDO[@]}" rm "$SERVICE_PATH"
        "${SUDO[@]}" systemctl daemon-reload
        echo "OK: Auto-fix service removed."
    else
        echo "INFO: Service file $SERVICE_PATH not found."
    fi
}

# Prints the ExecStart script path from the service file, without --repair.
_service_exec_script() {
    grep -m1 '^ExecStart=' "$SERVICE_PATH" | sed -E -e 's/^ExecStart=//' -e 's/ +--repair$//'
}

_warn_if_service_script_missing() {
    local script_path
    script_path=$(_service_exec_script)
    if [[ -n "$script_path" && ! -x "$script_path" ]]; then
        echo "WARNING: service points to missing script; run with --install-service"
    fi
}

_check_service_status() {
    if [ -f "$SERVICE_PATH" ]; then
        if systemctl is-enabled --quiet "$SERVICE_NAME"; then
            echo "Status: ENABLED"
        else
            echo "Status: DISABLED (File exists but not enabled)"
        fi
        _warn_if_service_script_missing
    else
        echo "Status: NOT INSTALLED"
    fi
}

_run_service_now() {
    echo ">> Running auto-fix service now..."
    if [ -f "$SERVICE_PATH" ]; then
        echo ">> Starting systemd service: $SERVICE_NAME"
        if "${SUDO[@]}" systemctl start "$SERVICE_NAME"; then
            echo "OK: Service started successfully."
        else
            echo "ERROR: Failed to start service. Falling back to manual repair..." >&2
            _apply_mounts
        fi
    else
        echo "INFO: Service not installed. Running manual repair directly..."
        _apply_mounts
    fi
}

# Read-only report: fstab verification, managed mounts and service status.
_print_fstab_verify() {
    echo ">> fstab verification (findmnt --verify):"
    if findmnt --verify --tab-file "$FSTAB_FILE"; then
        echo "OK: fstab verification passed."
    else
        echo "WARNING: fstab verification reported problems."
    fi
}

_print_managed_mount_status() {
    echo ">> Managed fstab entries:"
    if ! _has_managed_entries; then
        echo "INFO: No entries managed by this script found in $FSTAB_FILE."
        return 0
    fi

    _managed_fstab_lines | while read -r device_spec mount_point _; do
        local state="not mounted"
        if mountpoint -q "$mount_point"; then
            state="mounted"
        fi
        echo "$state: $mount_point ($device_spec)"
    done
}

_check_report() {
    _print_fstab_verify
    echo
    _print_managed_mount_status
    echo
    echo ">> Auto-fix service:"
    _check_service_status
}

#-------------------------------------------------------
# Interactive Menu
#-------------------------------------------------------
main() {
    echo "----------------------------------------"
    echo "  System FSTAB Auto-Mount Manager"
    echo "----------------------------------------"
    echo "This script helps manage fstab entries for auto-mounting drives."
    echo "It requires sudo privileges."
    echo

    while true; do
        echo "1) Add a new partition to fstab"
        echo "2) Remove a managed partition from fstab"
        echo "3) View managed fstab entries"
        echo "4) Enable Auto-Fix Service (on boot)"
        echo "5) Disable Auto-Fix Service"
        echo "6) Run Auto-Fix Service Now"
        echo "7) Exit"
        echo
        echo -n "Current Service "
        _check_service_status
        echo
        read -p "Choose an option: " choice

        case "$choice" in
            1)
                echo
                add_fstab_entry
                ;;
            2)
                echo
                remove_fstab_entry
                ;;
            3)
                echo
                view_managed_fstab_entries
                ;;
            4)
                echo
                _setup_auto_fix_service
                ;;
            5)
                echo
                _remove_auto_fix_service
                ;;
            6)
                echo
                _run_service_now
                ;;
            7)
                echo "Exiting."
                break
                ;;
            *)
                echo "Invalid option. Please try again."
                ;;
        esac
        echo
    done
}

# Run the matching action for the argument, or the interactive menu
case "${1:-}" in
    --repair) _apply_mounts ;;
    --install-service) _setup_auto_fix_service ;;
    --check) _check_report ;;
    *) main ;;
esac
