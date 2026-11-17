package menu

import (
	"context"
	"os/exec"
	"strings"
	"time"
	"unicode"

	"tui/internal/ui"
)

const (
	sysinfoTimeout  = 2 * time.Second
	sysinfoMaxLines = 6
	// sysinfoStructure lists the fastfetch modules shown in the panel.
	sysinfoStructure = "OS:Kernel:Uptime:CPU:Memory:GPU"
)

// sysinfoRunner returns the raw output of fastfetch.
type sysinfoRunner func() ([]byte, error)

// fastfetchRunner is the runner New uses. Tests replace it so they never start fastfetch.
var fastfetchRunner sysinfoRunner = runFastfetch

// runFastfetch runs fastfetch with plain output and no logo, and gives up after sysinfoTimeout.
func runFastfetch() ([]byte, error) {
	ctx, cancel := context.WithTimeout(context.Background(), sysinfoTimeout)
	defer cancel()
	cmd := exec.CommandContext(ctx, "fastfetch",
		"--logo", "none",
		"--pipe",
		"--structure", sysinfoStructure,
	)
	return cmd.Output()
}

// sysinfoLines returns the panel rows. It is empty when run fails or prints nothing.
func sysinfoLines(run sysinfoRunner) []string {
	out, err := run()
	if err != nil {
		return nil
	}
	return parseSysinfo(out)
}

// parseSysinfo turns fastfetch output into at most sysinfoMaxLines rows, skipping blank lines.
func parseSysinfo(out []byte) []string {
	var rows []string
	for _, raw := range strings.Split(string(out), "\n") {
		line := strings.TrimSpace(raw)
		if line == "" {
			continue
		}
		rows = append(rows, sysinfoRow(line))
		if len(rows) == sysinfoMaxLines {
			break
		}
	}
	return rows
}

// sysinfoRow styles one "label: value" line with a muted label. Other lines stay plain.
func sysinfoRow(line string) string {
	label, value, ok := strings.Cut(line, ":")
	if !ok {
		return line
	}
	return ui.Muted(sysinfoLabel(label)+":") + " " + strings.TrimSpace(value)
}

// sysinfoLabel drops the icon fastfetch puts before each key.
func sysinfoLabel(raw string) string {
	trimmed := strings.TrimLeftFunc(raw, func(r rune) bool { return !unicode.IsLetter(r) })
	return strings.TrimSpace(trimmed)
}
