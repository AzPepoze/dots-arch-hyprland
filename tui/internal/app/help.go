package app

import (
	"strings"

	"github.com/charmbracelet/lipgloss"

	"tui/internal/theme"
	"tui/internal/ui"
)

// helpBody lists the key hints as "key   label" rows.
func helpBody(hints []ui.KeyHint) string {
	if len(hints) == 0 {
		return ui.Muted("No keys for this screen.")
	}
	keyWidth := 0
	for _, h := range hints {
		keyWidth = max(keyWidth, lipgloss.Width(h.Key))
	}
	rows := []string{ui.Heading("Keys", theme.Electro), ""}
	for _, h := range hints {
		rows = append(rows, helpRow(h, keyWidth))
	}
	return strings.Join(rows, "\n")
}

func helpRow(h ui.KeyHint, keyWidth int) string {
	pad := strings.Repeat(" ", keyWidth-lipgloss.Width(h.Key)+3)
	return ui.Heading(h.Key, theme.Text) + pad + ui.Muted(h.Label)
}
