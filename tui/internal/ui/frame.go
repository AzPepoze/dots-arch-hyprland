package ui

import (
	"fmt"
	"strings"

	"github.com/charmbracelet/lipgloss"
	"github.com/charmbracelet/x/ansi"

	"tui/internal/theme"
)

const (
	minWidth  = 60
	minHeight = 18
	// frameChrome counts the rows Frame uses besides the body: header, two rules and keys.
	frameChrome = 4
	ellipsis    = "…"
)

// FrameParts holds the pieces of one screen.
type FrameParts struct {
	Width, Height int
	Header, Body  string
	Keys          string
}

// Frame lays out a screen as header, rule, body, rule and keys in exactly Height rows.
func Frame(p FrameParts) string {
	if p.Width < minWidth || p.Height < minHeight {
		return TooSmall(p.Width, p.Height)
	}
	rows := []string{Truncate(p.Header, p.Width), rule(p.Width)}
	rows = append(rows, fitBody(p.Body, p.Width, p.Height-frameChrome)...)
	rows = append(rows, rule(p.Width), Truncate(p.Keys, p.Width))
	return strings.Join(rows, "\n")
}

// TooSmall explains the minimum terminal size.
func TooSmall(width, height int) string {
	return fmt.Sprintf("Resize the terminal to at least %dx%d (now %dx%d)", minWidth, minHeight, width, height)
}

// Badge renders text as a bold label on the surface colour.
func Badge(text string, color lipgloss.TerminalColor) string {
	return lipgloss.NewStyle().
		Bold(true).
		Foreground(color).
		Background(theme.Surface).
		Padding(0, 1).
		Render(text)
}

// Pill renders the on or off state of a setting.
func Pill(on bool) string {
	if on {
		return Heading("on", theme.Ok)
	}
	return Muted("off")
}

// Confirm draws the question and detail inside a warning box. Keys are drawn by the caller.
func Confirm(question, detail string, width int) string {
	content := Heading(question, theme.Text) + "\n\n" + Muted(detail)
	return Box(content, theme.Warn, width-2, 1, 2)
}

// Toast renders a one-line result message, green when ok and red otherwise.
func Toast(text string, ok bool) string {
	if ok {
		return Heading("✓ "+text, theme.Ok)
	}
	return Heading("✗ "+text, theme.Danger)
}

// Truncate cuts s to width columns and ends it with an ellipsis when it is cut.
func Truncate(s string, width int) string {
	return ansi.Truncate(s, width, ellipsis)
}

// fitBody clips or pads body to exactly height rows of at most width columns.
func fitBody(body string, width, height int) []string {
	lines := strings.Split(body, "\n")
	rows := make([]string, height)
	for i := range rows {
		if i < len(lines) {
			rows[i] = Truncate(lines[i], width)
		}
	}
	return rows
}

func rule(width int) string {
	return lipgloss.NewStyle().Foreground(theme.Surface).Render(strings.Repeat("─", width))
}
