package app

import (
	"fmt"
	"os/exec"
	"time"

	tea "github.com/charmbracelet/bubbletea"

	"tui/internal/nav"
	"tui/internal/theme"
	"tui/internal/ui"
)

type result struct {
	title string
	err   error
	took  time.Duration
	rerun func() *exec.Cmd
}

// NewResult shows the outcome of a finished command. rerun is nil when the command cannot run again.
func NewResult(title string, err error, took time.Duration, rerun func() *exec.Cmd) nav.Screen {
	return &result{title: title, err: err, took: took, rerun: rerun}
}

func (r *result) Init() tea.Cmd { return nil }

func (r *result) Update(msg tea.Msg) (tea.Model, tea.Cmd) {
	key, ok := msg.(tea.KeyMsg)
	if !ok {
		return r, nil
	}
	switch key.String() {
	case "enter":
		return r, popCmd()
	case "r":
		if r.rerun != nil {
			return r, tea.Sequence(popCmd(), r.runCmd())
		}
	}
	return r, nil
}

func (r *result) View() string {
	if r.err != nil {
		return ui.Heading(r.title+" exited with an error. Output is above in the terminal history.", theme.Danger)
	}
	return ui.Heading("✓ "+r.title+" finished in "+formatTook(r.took), theme.Ok)
}

func (r *result) Title() string { return r.title }

func (r *result) Keys() []ui.KeyHint {
	keys := []ui.KeyHint{{Key: "enter", Label: "back"}}
	if r.rerun != nil {
		keys = append(keys, ui.KeyHint{Key: "r", Label: "run again"})
	}
	return keys
}

func (r *result) runCmd() tea.Cmd {
	return func() tea.Msg {
		return nav.Run{Title: r.title, Cmd: r.rerun}
	}
}

func popCmd() tea.Cmd {
	return func() tea.Msg { return nav.Pop{} }
}

// formatTook prints "2.1s" under a minute and "2m14s" from a minute on.
func formatTook(d time.Duration) string {
	if d < time.Minute {
		return fmt.Sprintf("%.1fs", d.Round(100*time.Millisecond).Seconds())
	}
	d = d.Round(time.Second)
	return fmt.Sprintf("%dm%ds", int(d/time.Minute), int(d%time.Minute/time.Second))
}
