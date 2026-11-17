package config

import (
	"fmt"
	"slices"
	"strings"

	tea "github.com/charmbracelet/bubbletea"
	"github.com/charmbracelet/lipgloss"

	"tui/internal/repo"
	"tui/internal/theme"
	"tui/internal/ui"
)

const (
	rowReplaceColor = iota
	rowModel
	rowRemoveBg
	rowSave
	rowCancel
)

type ConfigModel struct {
	config   AppConfig
	cursor   int
	models   []string
	modelIdx int
	width    int
	saved    bool
}

func NewConfigModel(r repo.Repo) ConfigModel {
	cfg := Load(r)
	models := ModelOptions(r)

	return ConfigModel{
		config:   cfg,
		models:   models,
		modelIdx: max(slices.Index(models, cfg.Model), 0),
		width:    80,
	}
}

func runForm(r repo.Repo) (ConfigModel, error) {
	p := tea.NewProgram(NewConfigModel(r))
	finalModel, err := p.Run()
	if err != nil {
		return ConfigModel{}, err
	}
	return finalModel.(ConfigModel), nil
}

func (m ConfigModel) Init() tea.Cmd {
	return nil
}

func (m ConfigModel) Update(msg tea.Msg) (tea.Model, tea.Cmd) {
	switch msg := msg.(type) {
	case tea.KeyMsg:
		switch msg.String() {
		case "q", "ctrl+c", "esc":
			return m, tea.Quit
		case "up", "k":
			if m.cursor > 0 {
				m.cursor--
			}
		case "down", "j":
			if m.cursor < rowCancel {
				m.cursor++
			}
		case "left", "h":
			if m.cursor == rowModel {
				if m.modelIdx > 0 {
					m.modelIdx--
					m.config.Model = m.models[m.modelIdx]
				}
			}
		case "right", "l":
			if m.cursor == rowModel {
				if m.modelIdx < len(m.models)-1 {
					m.modelIdx++
					m.config.Model = m.models[m.modelIdx]
				}
			}
		case " ", "enter":
			switch m.cursor {
			case rowReplaceColor:
				m.config.ReplaceColor = !m.config.ReplaceColor
			case rowModel:
				m.modelIdx = (m.modelIdx + 1) % len(m.models)
				m.config.Model = m.models[m.modelIdx]
			case rowRemoveBg:
				m.config.RemoveBg = !m.config.RemoveBg
			case rowSave:
				m.saved = true
				return m, tea.Quit
			case rowCancel:
				return m, tea.Quit
			}
		}
	case tea.WindowSizeMsg:
		m.width = msg.Width
	}
	return m, nil
}

// panelWidth fits the form box to the terminal, between 60 columns and the default 72.
func panelWidth(termWidth int) int {
	width := 72
	if termWidth > 0 {
		width = min(width, termWidth-8)
	}
	width = max(width, 60)
	if termWidth > 0 {
		width = min(width, termWidth)
	}
	return width
}

func boolValue(enabled bool) string {
	if enabled {
		return lipgloss.NewStyle().Foreground(theme.Green).Render("ENABLED (true)")
	}
	return lipgloss.NewStyle().Foreground(theme.Red).Render("DISABLED (false)")
}

// row lays out a label on the left and its value on the right of the box.
func (m ConfigModel) row(idx int, label, value string, boxWidth int) string {
	innerWidth := boxWidth - 6
	cursorWidth := lipgloss.Width(ui.Cursor(idx == m.cursor))
	spacing := max(innerWidth-cursorWidth-lipgloss.Width(label)-lipgloss.Width(value), 1)

	text := label + strings.Repeat(" ", spacing) + value
	return ui.Row(idx == m.cursor, text, theme.Green)
}

func (m ConfigModel) View() string {
	title := ui.Title("Az Arch Hyprland Configuration Editor", theme.Purple)
	boxWidth := panelWidth(m.width)

	lines := []string{
		m.row(rowReplaceColor, "Replace QuickShell Color to Catppuccin", boolValue(m.config.ReplaceColor), boxWidth),
		m.row(rowModel, "Hardware Model Mode", lipgloss.NewStyle().Foreground(theme.Blue).Render("< "+m.config.Model+" >"), boxWidth),
		m.row(rowRemoveBg, "Remove QuickShell Background image", boolValue(m.config.RemoveBg), boxWidth),
		"",
		ui.Row(m.cursor == rowSave, "[ Save Configuration & Reload ]", theme.Green),
		ui.Row(m.cursor == rowCancel, "[ Cancel & Exit ]", theme.Red),
	}

	content := lipgloss.JoinVertical(lipgloss.Left, lines...)
	box := ui.Box(content, theme.Blue, boxWidth, 1, 2)
	footer := ui.Hint("space/enter: toggle or select | left/right: change model | up/down: navigate")

	return fmt.Sprintf("\n%s\n\n%s\n\n%s\n", title, box, footer)
}
