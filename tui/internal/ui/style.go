package ui

import (
	"github.com/charmbracelet/lipgloss"

	"tui/internal/theme"
)

// Hint renders muted italic help text such as footers and subtitles.
func Hint(text string) string {
	return lipgloss.NewStyle().Foreground(theme.Muted).Italic(true).Render(text)
}

// Muted renders secondary text in the muted colour.
func Muted(text string) string {
	return lipgloss.NewStyle().Foreground(theme.Muted).Render(text)
}

// Active renders the focused text in bold green.
func Active(text string) string {
	return lipgloss.NewStyle().Foreground(theme.Ok).Bold(true).Render(text)
}

// Heading renders bold coloured text.
func Heading(text string, color lipgloss.TerminalColor) string {
	return lipgloss.NewStyle().Bold(true).Foreground(color).Render(text)
}

// Title renders a bold coloured screen title with side padding.
func Title(text string, color lipgloss.TerminalColor) string {
	return lipgloss.NewStyle().Bold(true).Foreground(color).Padding(0, 1).Render(text)
}

// TitleBox renders a bold title inside a rounded border. A width of 0 fits the text.
func TitleBox(text string, color lipgloss.TerminalColor, width int) string {
	return lipgloss.NewStyle().
		Bold(true).
		Foreground(color).
		Border(lipgloss.RoundedBorder()).
		BorderForeground(color).
		Padding(0, 2).
		Width(width).
		Render(text)
}

// Box draws content inside a rounded border of the given width.
func Box(content string, border lipgloss.TerminalColor, width, padY, padX int) string {
	return lipgloss.NewStyle().
		Border(lipgloss.RoundedBorder()).
		BorderForeground(border).
		Padding(padY, padX).
		Width(width).
		Render(content)
}
