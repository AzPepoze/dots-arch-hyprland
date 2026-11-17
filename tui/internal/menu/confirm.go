package menu

import (
	"strings"

	tea "github.com/charmbracelet/bubbletea"

	"tui/internal/nav"
	"tui/internal/ui"
)

// confirmScreen asks before an entry with Confirm set runs.
type confirmScreen struct {
	entry Entry
	width int
}

func newConfirm(entry Entry) *confirmScreen {
	return &confirmScreen{entry: entry}
}

func (c *confirmScreen) Init() tea.Cmd {
	return nil
}

func (c *confirmScreen) Update(msg tea.Msg) (tea.Model, tea.Cmd) {
	key, ok := msg.(tea.KeyMsg)
	if !ok {
		return c, nil
	}
	switch key.String() {
	case "y", "enter":
		return c, tea.Sequence(popCmd(), runCmd(c.entry))
	case "n", "esc", "b":
		return c, popCmd()
	}
	return c, nil
}

func (c *confirmScreen) View() string {
	return ui.Confirm(c.question(), c.detail(), c.width)
}

func (c *confirmScreen) Title() string {
	return "Confirm"
}

func (c *confirmScreen) Keys() []ui.KeyHint {
	return []ui.KeyHint{{Key: "y", Label: "run"}, {Key: "n", Label: "cancel"}}
}

func (c *confirmScreen) SetSize(w, _ int) {
	c.width = w
}

func (c *confirmScreen) question() string {
	return `Run "` + c.entry.Title + `"?`
}

// detail is the summary plus a line about what the entry changes.
func (c *confirmScreen) detail() string {
	parts := []string{c.entry.Summary}
	switch c.entry.Effect {
	case EffectSystem:
		parts = append(parts, "This changes your system.")
	case EffectReboot:
		parts = append(parts, "This reboots the machine.")
	}
	return strings.Join(parts, "\n\n")
}

func popCmd() tea.Cmd {
	return func() tea.Msg { return nav.Pop{} }
}

func runCmd(entry Entry) tea.Cmd {
	return func() tea.Msg {
		return nav.Run{Title: entry.Title, Cmd: entry.BuildCmd}
	}
}
