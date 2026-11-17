package menu

import "tui/internal/repo"

// mainOptions is the main menu, in display order.
func mainOptions(r repo.Repo) []MenuOption {
	return []MenuOption{
		{Text: "Run Package Installer", Action: actionInstall},
		{Text: "Open Configuration Editor", Action: actionConfig},
		{Text: "Load Dotfile Configurations", Script: r.Tool("load_configs.sh")},
		{Text: "Update System (Normal)", Script: r.UpdateScript(), Args: []string{"--skip-cursor", "--skip-gpu"}},
		{Text: "Update System (Full)", Script: r.UpdateScript(), Args: []string{"--full"}},
		{Text: "Open Utility Tools Menu", Action: actionUtils},
		{Text: "Wi-Fi Stability Workarounds", Script: r.Tool("configs/wifi_stability.sh")},
		{Text: "Quit", Action: actionQuit},
	}
}

// utilOptions is the utility tools menu, grouped under headed sections.
func utilOptions(r repo.Repo) []MenuOption {
	return []MenuOption{
		{Text: "--- Interactive Configurations ---", IsHeader: true},
		{Text: "Configure Cursor Theme", Script: r.Tool("configs/cursor.sh")},
		{Text: "Configure GPU Devices", Script: r.Tool("configs/gpu.sh")},
		{Text: "Manage Drives (fstab auto-mount)", Script: r.Tool("mount_drive_manager.sh")},
		{Text: "Select Boot Entry (Reboot)", Script: r.Tool("boot_to.sh")},
		{Text: "--- System Maintenance & Helpers ---", IsHeader: true},
		{Text: "Run System Cleanup", Script: r.Tool("utils/cleanup.sh")},
		{Text: "Empty Trash Files", Script: r.Tool("utils/clear_trash.sh")},
		{Text: "Rank Package Mirrors", Script: r.Tool("utils/rank_mirrors.sh")},
		{Text: "Compile Cursor Themes (win2xcur)", Script: r.Tool("utils/build_cursors.sh")},
		{Text: "Set Kitty as Default Terminal", Script: r.Tool("utils/set_kitty_main_terminal.sh")},
		{Text: "Force Reload QuickShell", Script: r.Tool("utils/force_reload_quickshell.sh")},
		{Text: "SSH Key Manager", Script: r.Tool("ssh_key_manager.sh")},
		{Text: "Reset QuickShell Settings (Illogical Impulse)", Script: r.Tool("utils/reset_quickshell.sh")},
		{Text: "--- Special Configurations & Fun ---", IsHeader: true},
		{Text: "Enable/Disable SDDM Autologin", Script: r.Tool("configs/auto_login.sh"), Sudo: true},
		{Text: "Amogus Sus Cowsay", Script: r.Tool("utils/amogus.sh")},
		{Text: "Back to Main Menu", Action: actionBack},
	}
}
