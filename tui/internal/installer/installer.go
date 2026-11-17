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

type GridBox struct {
	Title string
	Items []InstallItem
}

// groupByHeader splits the flat catalog into one box per header row.
func groupByHeader(items []InstallItem) []GridBox {
	var boxes []GridBox
	for _, item := range items {
		if item.IsHeader {
			boxes = append(boxes, GridBox{Title: strings.Trim(item.Text, "- ")})
			continue
		}
		if len(boxes) > 0 {
			last := len(boxes) - 1
			boxes[last].Items = append(boxes[last].Items, item)
		}
	}
	return boxes
}

// Commands returns the shell function of every selected item.
func Commands(boxes []GridBox) []string {
	var commands []string
	for _, box := range boxes {
		for _, item := range box.Items {
			if item.IsSelected && item.Func != "" {
				commands = append(commands, item.Func)
			}
		}
	}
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
