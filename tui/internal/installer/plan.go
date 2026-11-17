package installer

import (
	_ "embed"
	"fmt"
	"os"
	"strings"

	"tui/internal/repo"
)

//go:embed run_command.sh
var runCommandScript string

// minimalUseCase is the index of the "Minimal" profile, which selects nothing optional.
const minimalUseCase = 3

type useCaseProfile struct {
	label        string
	subtitle     string
	functions    map[string]bool
	previewItems []string
}

var useCaseProfiles = []useCaseProfile{
	{
		label:    "🎮  Gaming",
		subtitle: "Adds Steam, Discord, Vencord, Wallpaper Engine",
		functions: map[string]bool{
			"install_steam":                true,
			"install_discord":              true,
			"install_vencord":              true,
			"install_wallpaper_engine":     true,
			"install_wallpaper_engine_gui": true,
		},
		previewItems: []string{
			"  • Install Steam",
			"  • Install Discord + Vencord",
			"  • Install Linux Wallpaper Engine",
		},
	},
	{
		label:    "💻  Development",
		subtitle: "Adds npm, pnpm, bun, VS Code, Git Credential Manager",
		functions: map[string]bool{
			"install_npm":                     true,
			"install_pnpm":                    true,
			"install_bun":                     true,
			"install_vscode":                  true,
			"setup_git_credential_management": true,
		},
		previewItems: []string{
			"  • Install VS Code",
			"  • Install npm, pnpm, bun",
			"  • Setup Git Credential Management",
		},
	},
	{
		label:    "🌐  General / Daily",
		subtitle: "Essentials + common apps, nothing extra",
	},
	{
		label:    "⚡  Minimal",
		subtitle: "Essential packages only, nothing optional",
	},
}

// applyPreset selects items from the chosen hardware, GPU and use-case answers.
func (m *InstallerModel) applyPreset() {
	m.forEachItem(func(item *InstallItem) {
		item.IsSelected = m.presetSelected(*item)
	})
}

func (m InstallerModel) presetSelected(item InstallItem) bool {
	switch {
	case item.Type == ItemTypeEssential:
		return true
	case m.useCaseIdx == minimalUseCase:
		return false
	case item.Func == "install_detected_graphics_stack":
		return m.graphicsIdx == 0
	case item.Func == "install_laptop_power_diagnostics":
		return false
	case m.useCaseIdx < len(useCaseProfiles):
		return useCaseProfiles[m.useCaseIdx].functions[item.Func]
	default:
		return false
	}
}

func (m *InstallerModel) bulkSelect(key string) {
	switch key {
	case "a":
		m.setSelected(func(InstallItem) bool { return true })
	case "n":
		m.setSelected(func(InstallItem) bool { return false })
	case "e":
		m.setSelected(func(item InstallItem) bool { return item.Type == ItemTypeEssential })
	case "o":
		m.setSelected(func(item InstallItem) bool {
			return item.Type == ItemTypeEssential || item.Type == ItemTypeEssentialLaptop
		})
	}
}

func (m *InstallerModel) setSelected(pred func(InstallItem) bool) {
	m.forEachItem(func(item *InstallItem) {
		item.IsSelected = pred(*item)
	})
}

func (m *InstallerModel) forEachItem(fn func(*InstallItem)) {
	for bIdx := range m.boxes {
		for iIdx := range m.boxes[bIdx].Items {
			fn(&m.boxes[bIdx].Items[iIdx])
		}
	}
}

// collectCommands returns the shell function of every selected item.
func (m InstallerModel) collectCommands() []string {
	var commands []string
	m.forEachItem(func(item *InstallItem) {
		if item.IsSelected && item.Func != "" {
			commands = append(commands, item.Func)
		}
	})
	return commands
}

// generateInstallScript builds the bash script that sources the libraries and modules, then runs each command.
func generateInstallScript(r repo.Repo, commands []string) string {
	lines := []string{
		"#!/bin/bash",
		"trap 'echo; read -p \"--- Script finished. Press Enter to close. ---\"' EXIT",
		runCommandScript,
		fmt.Sprintf("source %s", r.Lib()),
	}

	for _, module := range installModules(r) {
		lines = append(lines, fmt.Sprintf("source %s", module))
	}

	for _, cmd := range commands {
		lines = append(lines, fmt.Sprintf("run_command %q", cmd))
	}

	return strings.Join(lines, "\n")
}

// installModules lists the install/*.sh paths in name order.
func installModules(r repo.Repo) []string {
	files, _ := os.ReadDir(r.InstallDir())
	var modules []string
	for _, f := range files {
		if !f.IsDir() && strings.HasSuffix(f.Name(), ".sh") {
			modules = append(modules, r.Install(f.Name()))
		}
	}
	return modules
}
