// Package nav holds the screen stack messages that screens send to the app.
package nav

import (
	"os/exec"
	"time"

	tea "github.com/charmbracelet/bubbletea"

	"tui/internal/ui"
)

// Screen is a tea.Model with a title and key hints for the frame and help overlay.
type Screen interface {
	tea.Model
	Title() string
	Keys() []ui.KeyHint
}

// SizeScreen is implemented by screens that need the terminal size. The app calls it on every resize.
type SizeScreen interface {
	SetSize(w, h int)
}

// Push opens Screen on top of the stack.
type Push struct{ Screen Screen }

// Pop closes the top screen. It does nothing at the root.
type Pop struct{}

// Replace swaps the top screen for Screen.
type Replace struct{ Screen Screen }

// Toast shows a one-line message.
type Toast struct {
	Text string
	OK   bool
}

// Run runs an external command with the terminal handed over to it.
// Cmd is a factory so the result screen can build the command again.
// When Then is nil, the result screen opens after the command ends.
type Run struct {
	Title string
	Cmd   func() *exec.Cmd
	Then  Screen
}

// ResultDone is sent when a Run command ends.
type ResultDone struct {
	Title string
	Err   error
	Took  time.Duration
}
