package main

import (
	"os"

	"tui/internal/app"
	"tui/internal/config"
	"tui/internal/installer"
	"tui/internal/logger"
	"tui/internal/menu"
	"tui/internal/nav"
	"tui/internal/repo"
)

const defaultCommand = "menu"

func main() {
	cmd, ok := parseCommand(os.Args[1:])
	if !ok {
		logger.Error("main", "Unknown command: %s. Usage: tui [menu|install|config]", cmd)
		os.Exit(1)
	}

	r, err := repo.Find()
	if err != nil {
		logger.Error("main", "Error: %v", err)
		os.Exit(1)
	}

	if err := app.Run(menu.New(r), startScreen(cmd, r)); err != nil {
		logger.Error(cmd, "%s error: %v", errorLabel(cmd), err)
		os.Exit(1)
	}
}

// parseCommand returns the command name and whether it is a known command.
// With no argument the command is the Home screen ("menu").
func parseCommand(args []string) (string, bool) {
	if len(args) == 0 {
		return defaultCommand, true
	}
	switch args[0] {
	case "menu", "install", "config":
		return args[0], true
	}
	return args[0], false
}

// startScreen returns the screen opened after Home, or nil for the Home screen itself.
func startScreen(cmd string, r repo.Repo) nav.Screen {
	switch cmd {
	case "install":
		return installer.NewWizard(r)
	case "config":
		return config.NewSettings(r)
	}
	return nil
}

func errorLabel(cmd string) string {
	switch cmd {
	case "install":
		return "Installer"
	case "config":
		return "Config Editor"
	}
	return "Main Menu"
}
