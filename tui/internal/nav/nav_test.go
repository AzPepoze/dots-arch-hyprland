package nav

import (
	tea "github.com/charmbracelet/bubbletea"

	"tui/internal/ui"
)

type fakeScreen struct{}

func (*fakeScreen) Init() tea.Cmd                       { return nil }
func (*fakeScreen) Update(tea.Msg) (tea.Model, tea.Cmd) { return nil, nil }
func (*fakeScreen) View() string                        { return "" }
func (*fakeScreen) Title() string                       { return "fake" }
func (*fakeScreen) Keys() []ui.KeyHint                  { return nil }

// Keeps the Screen contract checked at compile time.
var _ Screen = (*fakeScreen)(nil)
