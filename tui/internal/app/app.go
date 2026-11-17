// Package app runs the screen stack, routes messages and draws the frame.
package app

import (
	"os/exec"
	"strings"
	"time"

	tea "github.com/charmbracelet/bubbletea"
	"github.com/charmbracelet/lipgloss"

	"tui/internal/nav"
	"tui/internal/theme"
	"tui/internal/ui"
)

const toastDuration = 3 * time.Second

// pauseScript runs the command, then waits for Enter and exits with the command's status.
const pauseScript = `"$@"; status=$?; echo; echo "Press enter to return to the menu..."; read -r _; exit $status`

// toastExpired clears the toast with the matching id.
type toastExpired struct{ id int }

type model struct {
	stack    []nav.Screen
	width    int
	height   int
	toast    string
	toastOK  bool
	toastID  int
	running  *nav.Run
	helpOpen bool
}

// Run starts the app with home at the bottom of the stack and start on top when it is not nil.
func Run(home nav.Screen, start nav.Screen) error {
	m := &model{stack: []nav.Screen{home}}
	if start != nil {
		m.stack = append(m.stack, start)
	}
	p := tea.NewProgram(m, tea.WithAltScreen(), tea.WithMouseCellMotion())
	_, err := p.Run()
	return err
}

func (m *model) Init() tea.Cmd {
	cmds := make([]tea.Cmd, 0, len(m.stack))
	for _, s := range m.stack {
		cmds = append(cmds, s.Init())
	}
	return tea.Batch(cmds...)
}

func (m *model) Update(msg tea.Msg) (tea.Model, tea.Cmd) {
	switch msg := msg.(type) {
	case tea.WindowSizeMsg:
		m.width, m.height = msg.Width, msg.Height
		m.sizeAll()
		return m, nil
	case tea.KeyMsg:
		return m.handleKey(msg)
	case nav.Push:
		return m.push(msg.Screen)
	case nav.Pop:
		m.pop()
		return m, nil
	case nav.Replace:
		return m.replace(msg.Screen)
	case nav.Toast:
		return m.showToast(msg)
	case toastExpired:
		m.clearToast(msg.id)
		return m, nil
	case nav.Run:
		return m.run(msg)
	case nav.ResultDone:
		return m.finishRun(msg)
	}
	return m.updateTop(msg)
}

func (m *model) handleKey(key tea.KeyMsg) (tea.Model, tea.Cmd) {
	switch {
	case key.String() == "ctrl+c":
		return m, tea.Quit
	case m.helpOpen:
		if k := key.String(); k == "?" || k == "esc" {
			m.helpOpen = false
		}
		return m, nil
	case key.String() == "?":
		m.helpOpen = true
		return m, nil
	}
	return m.updateTop(key)
}

func (m *model) push(s nav.Screen) (tea.Model, tea.Cmd) {
	m.stack = append(m.stack, s)
	m.size(s)
	return m, s.Init()
}

// pop removes the top screen. The root screen stays.
func (m *model) pop() {
	if len(m.stack) > 1 {
		m.stack = m.stack[:len(m.stack)-1]
	}
}

func (m *model) replace(s nav.Screen) (tea.Model, tea.Cmd) {
	if len(m.stack) == 0 {
		return m.push(s)
	}
	m.stack[len(m.stack)-1] = s
	m.size(s)
	return m, s.Init()
}

func (m *model) showToast(t nav.Toast) (tea.Model, tea.Cmd) {
	m.toastID++
	m.toast, m.toastOK = t.Text, t.OK
	id := m.toastID
	expire := func(time.Time) tea.Msg { return toastExpired{id: id} }
	return m, tea.Tick(toastDuration, expire)
}

func (m *model) clearToast(id int) {
	if id == m.toastID {
		m.toast = ""
	}
}

func (m *model) run(r nav.Run) (tea.Model, tea.Cmd) {
	m.running = &r
	start := time.Now()
	cmd := tea.ExecProcess(withPause(r.Cmd()), func(err error) tea.Msg {
		return nav.ResultDone{Title: r.Title, Err: err, Took: time.Since(start)}
	})
	return m, cmd
}

// finishRun opens the result screen, or replaces the top with the run's Then screen.
func (m *model) finishRun(done nav.ResultDone) (tea.Model, tea.Cmd) {
	run := m.running
	m.running = nil
	if run != nil && run.Then != nil {
		return m.replace(run.Then)
	}
	return m.push(NewResult(done.Title, done.Err, done.Took, rerunOf(run)))
}

// withPause wraps c so the output stays visible until Enter is pressed.
func withPause(c *exec.Cmd) *exec.Cmd {
	wrapped := exec.Command("bash", append([]string{"-c", pauseScript, "pause"}, c.Args...)...)
	wrapped.Stdin = c.Stdin
	wrapped.Stdout = c.Stdout
	wrapped.Stderr = c.Stderr
	return wrapped
}

func rerunOf(run *nav.Run) func() *exec.Cmd {
	if run == nil {
		return nil
	}
	return run.Cmd
}

func (m *model) updateTop(msg tea.Msg) (tea.Model, tea.Cmd) {
	top := m.top()
	if top == nil {
		return m, nil
	}
	next, cmd := top.Update(msg)
	if s, ok := next.(nav.Screen); ok {
		m.stack[len(m.stack)-1] = s
	}
	return m, cmd
}

func (m *model) View() string {
	return ui.Frame(ui.FrameParts{
		Width:  m.width,
		Height: m.height,
		Header: m.header(),
		Body:   m.body(),
		Keys:   m.keys(),
	})
}

// header puts the wordmark on the left and the screen title on the right.
func (m *model) header() string {
	left := ui.Heading("az arch", theme.Electro)
	right := ""
	if top := m.top(); top != nil {
		right = ui.Muted(top.Title())
	}
	gap := max(1, m.width-lipgloss.Width(left)-lipgloss.Width(right))
	return left + strings.Repeat(" ", gap) + right
}

func (m *model) body() string {
	content := m.content()
	if m.toast == "" {
		return content
	}
	return ui.Toast(m.toast, m.toastOK) + "\n\n" + content
}

func (m *model) content() string {
	if m.helpOpen {
		return helpBody(m.topKeys())
	}
	if top := m.top(); top != nil {
		return top.View()
	}
	return ""
}

func (m *model) keys() string {
	if m.helpOpen {
		return ui.KeyBar(ui.KeyHint{Key: "esc", Label: "close help"})
	}
	if m.top() == nil {
		return ""
	}
	return ui.KeyBar(m.topKeys()...)
}

func (m *model) topKeys() []ui.KeyHint {
	if top := m.top(); top != nil {
		return top.Keys()
	}
	return nil
}

func (m *model) top() nav.Screen {
	if len(m.stack) == 0 {
		return nil
	}
	return m.stack[len(m.stack)-1]
}

// size gives a screen the current terminal size when it wants one.
func (m *model) size(s nav.Screen) {
	if ss, ok := s.(nav.SizeScreen); ok {
		ss.SetSize(m.width, m.height)
	}
}

func (m *model) sizeAll() {
	for _, s := range m.stack {
		m.size(s)
	}
}
