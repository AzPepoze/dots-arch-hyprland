package installer

import (
	"os"

	tea "github.com/charmbracelet/bubbletea"

	"tui/internal/repo"
	"tui/internal/runner"
)

// Run opens the installer and, when packages are chosen, runs them as a generated script.
func Run(r repo.Repo) error {
	finalModel, err := tea.NewProgram(NewInstallerModel(r)).Run()
	if err != nil {
		return err
	}

	model := finalModel.(InstallerModel)
	if len(model.selectedCmd) == 0 {
		return nil
	}
	return runScript(generateInstallScript(r, model.selectedCmd))
}

// runScript writes content to a temporary file, runs it with bash and removes the file.
func runScript(content string) error {
	tmpFile, err := os.CreateTemp("", "az-install-*.sh")
	if err != nil {
		return err
	}
	defer os.Remove(tmpFile.Name())

	if _, err := tmpFile.WriteString(content); err != nil {
		return err
	}
	if err := tmpFile.Close(); err != nil {
		return err
	}

	if err := os.Chmod(tmpFile.Name(), 0755); err != nil {
		return err
	}
	return runner.Bash(tmpFile.Name()).Run()
}
