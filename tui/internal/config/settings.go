package config

import (
	"os/exec"
	"slices"
	"strings"

	tea "github.com/charmbracelet/bubbletea"
	"github.com/charmbracelet/lipgloss"

	"tui/internal/nav"
	"tui/internal/repo"
	"tui/internal/runner"
	"tui/internal/theme"
	"tui/internal/ui"
)

const (
	rowReplaceColor = iota
	rowModel
	rowRemoveBg
	rowSave
	rowBack
	rowCount
)

// settingsPadding covers the frame padding and the cursor marker in a setting row.
const settingsPadding = 8

var rowHelp = [rowCount]string{
	rowReplaceColor: "Recolors the QuickShell panels to the Catppuccin palette.",
	rowModel:        "Picks which folder under dots/ is applied to this machine.",
	rowRemoveBg:     "Removes the background image from the QuickShell panels.",
	rowSave:         "Saves config.json and reloads the dotfiles.",
	rowBack:         "Goes back to the previous screen.",
}

type settingsModel struct {
	repo       repo.Repo
	cfg        AppConfig
	saved      AppConfig
	models     []string
	cursor     int
	width      int
	height     int
	confirming bool
}

// NewSettings returns the settings screen, loaded from config.json.
func NewSettings(r repo.Repo) nav.Screen {
	cfg := Load(r)
	return &settingsModel{
		repo:   r,
		cfg:    cfg,
		saved:  cfg,
		models: ModelOptions(r),
	}
}

func (m *settingsModel) Init() tea.Cmd {
	return nil
}

func (m *settingsModel) Update(msg tea.Msg) (tea.Model, tea.Cmd) {
	key, ok := msg.(tea.KeyMsg)
	if !ok {
		return m, nil
	}
	if m.confirming {
		return m, m.updateConfirm(key.String())
	}
	return m, m.updateKey(key.String())
}

func (m *settingsModel) updateConfirm(key string) tea.Cmd {
	switch key {
	case "y":
		m.cfg = m.saved
		m.confirming = false
		return emit(nav.Pop{})
	case "n", "esc":
		m.confirming = false
	}
	return nil
}

func (m *settingsModel) updateKey(key string) tea.Cmd {
	switch key {
	case "up", "k":
		m.moveCursor(-1)
	case "down", "j":
		m.moveCursor(1)
	case "left", "h":
		m.changeModel(-1)
	case "right", "l":
		m.changeModel(1)
	case " ", "enter":
		return m.choose()
	case "esc", "b":
		return m.leave()
	case "q":
		return m.quit()
	}
	return nil
}

func (m *settingsModel) moveCursor(step int) {
	m.cursor = min(max(m.cursor+step, 0), rowBack)
}

// changeModel only acts on the model row, so left and right stay free elsewhere.
func (m *settingsModel) changeModel(step int) {
	if m.cursor == rowModel {
		m.cycleModel(step)
	}
}

func (m *settingsModel) cycleModel(step int) {
	n := len(m.models)
	if n == 0 {
		return
	}
	idx := max(slices.Index(m.models, m.cfg.Model), 0)
	m.cfg.Model = m.models[(idx+step+n)%n]
}

func (m *settingsModel) choose() tea.Cmd {
	switch m.cursor {
	case rowReplaceColor:
		m.cfg.ReplaceColor = !m.cfg.ReplaceColor
	case rowModel:
		m.cycleModel(1)
	case rowRemoveBg:
		m.cfg.RemoveBg = !m.cfg.RemoveBg
	case rowSave:
		return m.save()
	case rowBack:
		return m.leave()
	}
	return nil
}

func (m *settingsModel) save() tea.Cmd {
	if err := Save(m.repo, m.cfg); err != nil {
		return emit(nav.Toast{Text: "Could not save config.json: " + err.Error(), OK: false})
	}
	m.saved = m.cfg
	return emit(nav.Run{
		Title: "Save settings",
		Cmd:   m.reloadCommand(),
	})
}

func (m *settingsModel) reloadCommand() func() *exec.Cmd {
	r := m.repo
	return func() *exec.Cmd {
		return runner.Bash(r.Tool("load_configs.sh"), "--skip-gpu", "--skip-cursor")
	}
}

// leave pops the screen, or asks first when there are unsaved changes.
func (m *settingsModel) leave() tea.Cmd {
	if m.dirty() {
		m.confirming = true
		return nil
	}
	return emit(nav.Pop{})
}

// quit quits the app, or asks first when there are unsaved changes.
func (m *settingsModel) quit() tea.Cmd {
	if m.dirty() {
		m.confirming = true
		return nil
	}
	return tea.Quit
}

func (m *settingsModel) dirty() bool {
	return m.cfg != m.saved
}

func (m *settingsModel) Title() string {
	return m.heading()
}

func (m *settingsModel) Keys() []ui.KeyHint {
	if m.confirming {
		return []ui.KeyHint{{Key: "y", Label: "discard"}, {Key: "n", Label: "keep editing"}}
	}
	return []ui.KeyHint{
		{Key: "up/down", Label: "move"},
		{Key: "space", Label: "choose"},
		{Key: "left/right", Label: "model"},
		{Key: "esc", Label: "back"},
		{Key: "q", Label: "quit"},
	}
}

func (m *settingsModel) SetSize(w, h int) {
	m.width = w
	m.height = h
}

func (m *settingsModel) View() string {
	return m.body()
}

func (m *settingsModel) heading() string {
	if m.dirty() {
		return "Settings *"
	}
	return "Settings"
}

func (m *settingsModel) body() string {
	if m.confirming {
		return ui.Confirm("Discard unsaved changes?", "Your edits will be lost.", m.width)
	}
	return strings.Join([]string{
		m.settingRow(rowReplaceColor, "Replace QuickShell color with Catppuccin", ui.Pill(m.cfg.ReplaceColor)),
		m.settingRow(rowModel, "Hardware model", m.cfg.Model),
		m.settingRow(rowRemoveBg, "Remove QuickShell background image", ui.Pill(m.cfg.RemoveBg)),
		"",
		ui.Row(m.cursor == rowSave, "Save and reload dotfiles", theme.Ok),
		ui.Row(m.cursor == rowBack, "Back", theme.Electro),
		"",
		ui.Muted(rowHelp[m.cursor]),
	}, "\n")
}

// settingRow puts the label on the left and the value on the right of the body.
func (m *settingsModel) settingRow(row int, label, value string) string {
	gap := max(m.width-lipgloss.Width(label)-lipgloss.Width(value)-settingsPadding, 1)
	text := label + strings.Repeat(" ", gap) + value
	return ui.Row(m.cursor == row, text, theme.Electro)
}

// emit returns a command that sends msg to the app.
func emit(msg tea.Msg) tea.Cmd {
	return func() tea.Msg { return msg }
}
