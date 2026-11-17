package menu

import (
	"fmt"
	"os"
	"os/exec"

	tea "github.com/charmbracelet/bubbletea"
	"github.com/charmbracelet/lipgloss"

	"tui/internal/logger"
	"tui/internal/repo"
	"tui/internal/runner"
	"tui/internal/theme"
	"tui/internal/ui"
)

type MenuState int

const (
	StateMainMenu MenuState = iota
	StateUtilsMenu
	StateWaitingKey
)

type MenuAction int

const (
	actionNone MenuAction = iota
	actionInstall
	actionConfig
	actionUtils
	actionQuit
	actionBack
)

type MenuOption struct {
	Text     string
	IsHeader bool
	Action   MenuAction
	Script   string
	Args     []string
	Sudo     bool
}

type processFinishedMsg struct {
	err error
}

type MenuModel struct {
	state      MenuState
	cursor     int
	mainOpts   []MenuOption
	utilOpts   []MenuOption
	nextState  MenuState
	processErr error
}

func NewMenuModel(r repo.Repo) MenuModel {
	return MenuModel{
		state:    StateMainMenu,
		mainOpts: mainOptions(r),
		utilOpts: utilOptions(r),
	}
}

func (m MenuModel) Init() tea.Cmd {
	return nil
}

func (m MenuModel) Update(msg tea.Msg) (tea.Model, tea.Cmd) {
	switch msg := msg.(type) {
	case processFinishedMsg:
		m.state = StateWaitingKey
		m.processErr = msg.err
		if msg.err != nil {
			logger.Error("menu", "Process failed: %v", msg.err)
		}
		return m, nil
	case tea.KeyMsg:
		if m.state == StateWaitingKey {
			if msg.String() == "enter" {
				m.state = m.nextState
				if m.state == StateUtilsMenu {
					m.cursor = 1
				} else {
					m.cursor = 0
				}
			}
			return m, nil
		}

		opts := m.mainOpts
		if m.state == StateUtilsMenu {
			opts = m.utilOpts
		}

		switch msg.String() {
		case "q", "ctrl+c":
			return m, tea.Quit
		case "up", "k":
			if m.cursor > 0 {
				m.cursor--
				for m.cursor > 0 && opts[m.cursor].IsHeader {
					m.cursor--
				}
				if opts[m.cursor].IsHeader {
					for i, opt := range opts {
						if !opt.IsHeader {
							m.cursor = i
							break
						}
					}
				}
			}
		case "down", "j":
			if m.cursor < len(opts)-1 {
				m.cursor++
				for m.cursor < len(opts)-1 && opts[m.cursor].IsHeader {
					m.cursor++
				}
				if opts[m.cursor].IsHeader {
					m.cursor = len(opts) - 1
				}
			}
		case "enter", " ":
			switch m.state {
			case StateMainMenu:
				return m.handleMainSelect()
			case StateUtilsMenu:
				return m.handleUtilsSelect()
			}
		}
	}
	return m, nil
}

func (m MenuModel) handleMainSelect() (tea.Model, tea.Cmd) {
	return m.selectOption(StateMainMenu, m.mainOpts[m.cursor])
}

func (m MenuModel) handleUtilsSelect() (tea.Model, tea.Cmd) {
	return m.selectOption(StateUtilsMenu, m.utilOpts[m.cursor])
}

func (m MenuModel) selectOption(next MenuState, opt MenuOption) (tea.Model, tea.Cmd) {
	switch opt.Action {
	case actionInstall:
		return m.run(next, exec.Command(os.Args[0], "install"))
	case actionConfig:
		return m.run(next, exec.Command(os.Args[0], "config"))
	case actionUtils:
		m.state = StateUtilsMenu
		m.cursor = 1
		return m, nil
	case actionQuit:
		return m, tea.Quit
	case actionBack:
		m.state = StateMainMenu
		m.cursor = 0
		return m, nil
	}

	if opt.Script != "" {
		return m.runScript(next, opt)
	}
	return m, nil
}

func (m MenuModel) runScript(next MenuState, opt MenuOption) (tea.Model, tea.Cmd) {
	if opt.Sudo {
		args := append([]string{"bash", opt.Script}, opt.Args...)
		return m.run(next, exec.Command("sudo", args...))
	}
	return m.run(next, runner.Bash(opt.Script, opt.Args...))
}

func (m MenuModel) run(next MenuState, c *exec.Cmd) (tea.Model, tea.Cmd) {
	m.nextState = next
	m.processErr = nil
	return m, tea.ExecProcess(c, func(err error) tea.Msg {
		return processFinishedMsg{err}
	})
}

func (m MenuModel) View() string {
	if m.state == StateWaitingKey {
		message := "Process finished. Press Enter to return to the menu..."
		if m.processErr != nil {
			message = fmt.Sprintf("Process failed: %v. Press Enter to return to the menu...", m.processErr)
		}
		return lipgloss.NewStyle().Foreground(theme.Green).Bold(true).Render("\n" + message + "\n")
	}

	headerColor := theme.Blue
	titleText := "Az Arch Hyprland Management Menu"
	opts := m.mainOpts

	if m.state == StateUtilsMenu {
		headerColor = theme.Purple
		titleText = "System Utility CLI Tools"
		opts = m.utilOpts
	}

	lines := []string{ui.TitleBox(titleText, headerColor, 0), ""}
	lines = append(lines, m.renderOptions(opts)...)

	lines = append(lines, "")
	lines = append(lines, ui.Hint("up/down or j/k: navigate | enter/space: select | q: quit"))

	return lipgloss.JoinVertical(lipgloss.Left, lines...) + "\n"
}

// renderOptions draws the numbered rows and section headers of one menu.
func (m MenuModel) renderOptions(opts []MenuOption) []string {
	var lines []string
	index := 1
	for i, opt := range opts {
		if opt.IsHeader {
			lines = append(lines, "", ui.Heading(opt.Text, theme.Red))
			continue
		}

		text := fmt.Sprintf("%d) %s", index, opt.Text)
		lines = append(lines, ui.Row(i == m.cursor, text, theme.Green))
		index++
	}
	return lines
}

func Run(r repo.Repo) error {
	c := exec.Command("fastfetch")
	c.Stdout = os.Stdout
	c.Stderr = os.Stderr
	_ = c.Run()
	logger.Info("menu", "Starting main menu")

	m := NewMenuModel(r)
	p := tea.NewProgram(m)
	_, err := p.Run()
	return err
}
