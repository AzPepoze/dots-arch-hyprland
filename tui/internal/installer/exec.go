package installer

import (
	"os"
	"os/exec"
)

// writeScript saves content to a new executable temp file and returns its path.
func writeScript(content string) (string, error) {
	file, err := os.CreateTemp("", "az-install-*.sh")
	if err != nil {
		return "", err
	}
	if _, err := file.WriteString(content); err != nil {
		file.Close()
		return "", err
	}
	if err := file.Close(); err != nil {
		return "", err
	}
	if err := os.Chmod(file.Name(), 0755); err != nil {
		return "", err
	}
	return file.Name(), nil
}

// failedCommand prints err and exits 1, used when the script cannot be written.
func failedCommand(err error) *exec.Cmd {
	return exec.Command("sh", "-c", `echo "$1" >&2; exit 1`, "sh", err.Error())
}
