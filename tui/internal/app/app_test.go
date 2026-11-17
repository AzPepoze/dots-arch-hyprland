package app

import (
	"bytes"
	"os/exec"
	"strings"
	"testing"
	"time"

	tea "github.com/charmbracelet/bubbletea"

	"tui/internal/nav"
	"tui/internal/ui"
)

type fakeScreen struct {
	title         string
	width, height int
}

func (f *fakeScreen) Init() tea.Cmd                       { return nil }
func (f *fakeScreen) Update(tea.Msg) (tea.Model, tea.Cmd) { return f, nil }
func (f *fakeScreen) View() string                        { return "" }
func (f *fakeScreen) Title() string                       { return f.title }
func (f *fakeScreen) Keys() []ui.KeyHint                  { return nil }
func (f *fakeScreen) SetSize(w, h int)                    { f.width, f.height = w, h }

func newModel(screens ...nav.Screen) *model {
	return &model{stack: screens}
}

func send(t *testing.T, m *model, msg tea.Msg) *model {
	t.Helper()
	next, _ := m.Update(msg)
	got, ok := next.(*model)
	if !ok {
		t.Fatalf("Update returned %T, want *model", next)
	}
	return got
}

func TestPushThenPopReturnsToPrevious(t *testing.T) {
	home := &fakeScreen{title: "home"}
	child := &fakeScreen{title: "child"}
	m := newModel(home)

	m = send(t, m, nav.Push{Screen: child})
	if m.top() != child {
		t.Fatalf("top after push = %v, want child", m.top())
	}

	m = send(t, m, nav.Pop{})
	if m.top() != home {
		t.Fatalf("top after pop = %v, want home", m.top())
	}
}

func TestPopAtRootDoesNothing(t *testing.T) {
	home := &fakeScreen{title: "home"}
	m := newModel(home)

	m = send(t, m, nav.Pop{})
	if len(m.stack) != 1 || m.top() != home {
		t.Fatalf("stack after pop at root = %d screens, want home only", len(m.stack))
	}
}

func TestResultDoneWithoutThenPushesResult(t *testing.T) {
	m := newModel(&fakeScreen{title: "home"})

	m = send(t, m, nav.ResultDone{Title: "Install packages", Took: time.Second})

	if _, ok := m.top().(*result); !ok {
		t.Fatalf("top = %T, want *result", m.top())
	}
	if len(m.stack) != 2 {
		t.Fatalf("stack size = %d, want 2", len(m.stack))
	}
}

func TestWindowSizeCallsSetSize(t *testing.T) {
	child := &fakeScreen{title: "child"}
	m := newModel(&fakeScreen{title: "home"}, child)

	m = send(t, m, tea.WindowSizeMsg{Width: 80, Height: 24})

	if child.width != 80 || child.height != 24 {
		t.Fatalf("SetSize got %dx%d, want 80x24", child.width, child.height)
	}
	if m.width != 80 || m.height != 24 {
		t.Fatalf("model size = %dx%d, want 80x24", m.width, m.height)
	}
}

func TestToastSetsText(t *testing.T) {
	m := newModel(&fakeScreen{title: "home"})

	m = send(t, m, nav.Toast{Text: "Saved", OK: true})

	if m.toast != "Saved" || !m.toastOK {
		t.Fatalf("toast = %q ok=%v, want \"Saved\" ok=true", m.toast, m.toastOK)
	}
}

func TestHelpToggles(t *testing.T) {
	m := newModel(&fakeScreen{title: "home"})

	m = send(t, m, tea.KeyMsg{Type: tea.KeyRunes, Runes: []rune("?")})
	if !m.helpOpen {
		t.Fatal("help not open after ?")
	}

	m = send(t, m, tea.KeyMsg{Type: tea.KeyEsc})
	if m.helpOpen {
		t.Fatal("help still open after esc")
	}
}

func TestWithPauseKeepsStatusAndWaitsForEnter(t *testing.T) {
	cmd := withPause(exec.Command("bash", "-c", "exit 3"))
	if len(cmd.Args) < 2 || cmd.Args[0] != "bash" || cmd.Args[1] != "-c" {
		t.Fatalf("Args = %v, want bash -c ...", cmd.Args)
	}

	var out bytes.Buffer
	cmd.Stdin = strings.NewReader("\n")
	cmd.Stdout = &out
	err := cmd.Run()

	exitErr, ok := err.(*exec.ExitError)
	if !ok || exitErr.ExitCode() != 3 {
		t.Fatalf("Run error = %v, want exit status 3", err)
	}
	if !strings.Contains(out.String(), "Press enter to return to the menu...") {
		t.Fatalf("output = %q, want pause prompt", out.String())
	}
}
