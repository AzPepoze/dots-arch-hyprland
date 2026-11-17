package ui

import "github.com/charmbracelet/lipgloss"

// Cursor returns the "> " marker for the focused row and a blank for the others.
func Cursor(active bool) string {
	if active {
		return "> "
	}
	return "  "
}

// Row prefixes text with the cursor marker and colours the focused row.
func Row(active bool, text string, color lipgloss.TerminalColor) string {
	line := Cursor(active) + text
	if !active {
		return line
	}
	return lipgloss.NewStyle().Foreground(color).Bold(true).Render(line)
}
