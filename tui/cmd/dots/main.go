package main

import (
	"os"

	"tui/internal/config"
	"tui/internal/installer"
	"tui/internal/logger"
	"tui/internal/menu"
	"tui/internal/repo"
)

func main() {
	cmd := "menu"
	if len(os.Args) >= 2 {
		cmd = os.Args[1]
	}

	r, err := repo.Find()
	if err != nil {
		logger.Error("main", "Error: %v", err)
		os.Exit(1)
	}
	switch cmd {
	case "menu":
		if err := menu.Run(r); err != nil {
			logger.Error("menu", "Main Menu error: %v", err)
			os.Exit(1)
		}
	case "install":
		if err := installer.Run(r); err != nil {
			logger.Error("installer", "Installer error: %v", err)
			os.Exit(1)
		}
	case "config":
		if err := config.Run(r); err != nil {
			logger.Error("config", "Config Editor error: %v", err)
			os.Exit(1)
		}
	default:
		logger.Error("main", "Unknown command: %s. Usage: tui [menu|install|config]", cmd)
		os.Exit(1)
	}
}
