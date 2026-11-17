package menu

import (
	"os/exec"
	"strings"

	"tui/internal/repo"
	"tui/internal/runner"
)

// Effect says what an entry changes on the machine. It is shown as text only.
type Effect int

const (
	EffectNone Effect = iota
	EffectSystem
	EffectReboot
)

// Group names, in tab order.
const (
	groupSetup    = "Setup"
	groupMaintain = "Maintain"
	groupHardware = "Hardware"
	groupExtras   = "Extras"
)

// Opens values for entries that open a screen instead of running a script.
const (
	opensInstaller = "installer"
	opensSettings  = "settings"
)

// Entry is one row of the home menu.
type Entry struct {
	Group   string
	Title   string
	Summary string
	Script  string
	Command string
	Args    []string
	Sudo    bool
	Effect  Effect
	Confirm bool
	Opens   string
}

// Text returns the effect as the words shown in the detail pane.
func (e Effect) Text() string {
	switch e {
	case EffectSystem:
		return "changes system"
	case EffectReboot:
		return "reboots"
	}
	return ""
}

// BuildCmd builds the command that runs the entry. It is the factory passed to nav.Run.
func (e Entry) BuildCmd() *exec.Cmd {
	if e.Command != "" {
		return exec.Command(e.Command)
	}
	if e.Sudo {
		return exec.Command("sudo", append([]string{"bash", e.Script}, e.Args...)...)
	}
	return runner.Bash(e.Script, e.Args...)
}

// Entries returns the home menu rows in display order.
func Entries(r repo.Repo) []Entry {
	return []Entry{
		{Group: groupSetup, Title: "Install packages", Summary: "Pick the packages to install with a guided setup.", Effect: EffectSystem, Opens: opensInstaller},
		{Group: groupSetup, Title: "Apply dotfiles", Summary: "Copy the dotfile configs into place.", Script: r.Tool("load_configs.sh"), Effect: EffectSystem, Confirm: true},
		{Group: groupSetup, Title: "Settings", Summary: "Change the theme color, the model and background removal.", Effect: EffectNone, Opens: opensSettings},

		{Group: groupMaintain, Title: "Update system", Summary: "Update packages and skip the cursor and GPU steps.", Script: r.UpdateScript(), Args: []string{"--skip-cursor", "--skip-gpu"}, Effect: EffectSystem, Confirm: true},
		{Group: groupMaintain, Title: "Update system, full", Summary: "Update packages and run every update step.", Script: r.UpdateScript(), Args: []string{"--full"}, Effect: EffectSystem, Confirm: true},
		{Group: groupMaintain, Title: "Clean up system", Summary: "Remove old packages and caches.", Script: r.Tool("utils/cleanup.sh"), Effect: EffectSystem, Confirm: true},
		{Group: groupMaintain, Title: "Empty trash", Summary: "Delete the files in the trash.", Script: r.Tool("utils/clear_trash.sh"), Effect: EffectNone},
		{Group: groupMaintain, Title: "Rank package mirrors", Summary: "Find the fastest package mirrors.", Script: r.Tool("utils/rank_mirrors.sh"), Effect: EffectSystem},
		{Group: groupMaintain, Title: "Reload QuickShell", Summary: "Restart the QuickShell panel.", Script: r.Tool("utils/force_reload_quickshell.sh"), Effect: EffectNone},
		{Group: groupMaintain, Title: "Reset QuickShell settings", Summary: "Restore the QuickShell settings to their defaults.", Script: r.Tool("utils/reset_quickshell.sh"), Effect: EffectSystem, Confirm: true},
		{Group: groupMaintain, Title: "Set Kitty as default terminal", Summary: "Make Kitty the default terminal.", Script: r.Tool("utils/set_kitty_main_terminal.sh"), Effect: EffectSystem},
		{Group: groupMaintain, Title: "Compile cursor themes", Summary: "Build cursor themes from Windows cursor files.", Script: r.Tool("utils/build_cursors.sh"), Effect: EffectNone},
		{Group: groupMaintain, Title: "SSH key manager", Summary: "Create and manage SSH keys.", Script: r.Tool("ssh_key_manager.sh"), Effect: EffectNone},

		{Group: groupHardware, Title: "Cursor theme", Summary: "Pick the cursor theme.", Script: r.Tool("configs/cursor.sh"), Effect: EffectSystem},
		{Group: groupHardware, Title: "GPU devices", Summary: "Configure the GPU devices.", Script: r.Tool("configs/gpu.sh"), Effect: EffectSystem},
		{Group: groupHardware, Title: "Wi-Fi stability", Summary: "Apply the Wi-Fi stability workarounds.", Script: r.Tool("configs/wifi_stability.sh"), Effect: EffectSystem},
		{Group: groupHardware, Title: "Drives (auto-mount)", Summary: "Set which drives mount at boot through fstab.", Script: r.Tool("mount_drive_manager.sh"), Effect: EffectSystem, Confirm: true},
		{Group: groupHardware, Title: "Boot entry (reboots)", Summary: "Pick the boot entry for the next start.", Script: r.Tool("boot_to.sh"), Effect: EffectReboot, Confirm: true},
		{Group: groupHardware, Title: "Auto login", Summary: "Turn SDDM auto login on or off.", Script: r.Tool("configs/auto_login.sh"), Sudo: true, Effect: EffectSystem, Confirm: true},

		{Group: groupExtras, Title: "System info", Summary: "Show system details with fastfetch.", Command: "fastfetch", Effect: EffectNone},
		{Group: groupExtras, Title: "Amogus cowsay", Summary: "Print a message in the amogus cow.", Script: r.Tool("utils/amogus.sh"), Effect: EffectNone},
	}
}

// entriesIn returns the entries of one group, in order.
func entriesIn(entries []Entry, group string) []Entry {
	var out []Entry
	for _, e := range entries {
		if e.Group == group {
			out = append(out, e)
		}
	}
	return out
}

// filterEntries returns the entries whose title contains query, ignoring case.
func filterEntries(entries []Entry, query string) []Entry {
	needle := strings.ToLower(query)
	var out []Entry
	for _, e := range entries {
		if strings.Contains(strings.ToLower(e.Title), needle) {
			out = append(out, e)
		}
	}
	return out
}
