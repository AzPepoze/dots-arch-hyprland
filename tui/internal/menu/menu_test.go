package menu

import (
	"path/filepath"
	"slices"
	"testing"

	tea "github.com/charmbracelet/bubbletea"

	"tui/internal/nav"
	"tui/internal/repo"
)

const testRoot = "/repo"

func newTestHome(t *testing.T) (nav.Screen, *homeScreen) {
	t.Helper()
	s := New(repo.New(testRoot))
	return s, s.(*homeScreen)
}

func key(t tea.KeyType) tea.KeyMsg {
	return tea.KeyMsg{Type: t}
}

func typeText(text string) tea.KeyMsg {
	return tea.KeyMsg{Type: tea.KeyRunes, Runes: []rune(text)}
}

// send delivers a key to the screen and returns the command it emits.
func send(s nav.Screen, msg tea.KeyMsg) tea.Cmd {
	_, cmd := s.Update(msg)
	return cmd
}

func emitted(t *testing.T, cmd tea.Cmd) tea.Msg {
	t.Helper()
	if cmd == nil {
		t.Fatal("no command emitted")
	}
	return cmd()
}

func TestDownMovesOneEntryAtATime(t *testing.T) {
	s, h := newTestHome(t)
	send(s, key(tea.KeyEnter))
	for i := 0; i < 2; i++ {
		send(s, key(tea.KeyDown))
		if h.cursor != i+1 {
			t.Fatalf("after %d downs cursor = %d", i+1, h.cursor)
		}
	}
	for range 10 {
		send(s, key(tea.KeyDown))
	}
	if last := len(h.visible()) - 1; h.cursor != last {
		t.Errorf("cursor = %d, want last index %d", h.cursor, last)
	}
}

func TestDownChangesGroupBeforeSelect(t *testing.T) {
	s, h := newTestHome(t)
	send(s, key(tea.KeyDown))
	if got := groupOrder[h.group]; got != groupMaintain {
		t.Errorf("group = %q, want %q", got, groupMaintain)
	}
	if h.showEntries() {
		t.Error("side menu open before enter")
	}
}

func TestEnterSelectsGroupAndEscReturns(t *testing.T) {
	s, h := newTestHome(t)
	send(s, key(tea.KeyEnter))
	if !h.showEntries() {
		t.Fatal("side menu not open after enter")
	}
	send(s, key(tea.KeyEsc))
	if h.showEntries() {
		t.Error("side menu still open after esc")
	}
}

func TestLeftRightDoNothing(t *testing.T) {
	s, h := newTestHome(t)
	send(s, key(tea.KeyRight))
	send(s, key(tea.KeyLeft))
	if h.group != 0 || h.showEntries() {
		t.Errorf("group = %d, entries open = %v; want 0 and closed", h.group, h.showEntries())
	}
}

func TestFindFiltersToOneEntry(t *testing.T) {
	s, h := newTestHome(t)
	send(s, typeText("/"))
	send(s, typeText("cowsay"))
	list := h.visible()
	if len(list) != 1 || list[0].Title != "Amogus cowsay" {
		t.Errorf("visible = %v, want only Amogus cowsay", list)
	}
}

func TestEscClearsFind(t *testing.T) {
	s, h := newTestHome(t)
	send(s, typeText("/"))
	send(s, typeText("cowsay"))
	send(s, key(tea.KeyEsc))
	if h.finding || h.query != "" {
		t.Errorf("finding = %v, query = %q; want cleared", h.finding, h.query)
	}
}

func TestEnterOnConfirmEntryPushesConfirm(t *testing.T) {
	s, _ := newTestHome(t)
	send(s, key(tea.KeyEnter))
	send(s, key(tea.KeyDown))
	msg := emitted(t, send(s, key(tea.KeyEnter)))
	push, ok := msg.(nav.Push)
	if !ok {
		t.Fatalf("got %T, want nav.Push", msg)
	}
	if _, ok := push.Screen.(*confirmScreen); !ok {
		t.Errorf("pushed %T, want *confirmScreen", push.Screen)
	}
}

func TestConfirmYesRunsAndNoPops(t *testing.T) {
	s, _ := newTestHome(t)
	send(s, key(tea.KeyEnter))
	send(s, key(tea.KeyDown))
	push := emitted(t, send(s, key(tea.KeyEnter))).(nav.Push)
	confirm := push.Screen

	if cmd := send(confirm, typeText("y")); cmd == nil {
		t.Error("y emitted no command")
	}
	if _, ok := emitted(t, send(confirm, typeText("n"))).(nav.Pop); !ok {
		t.Error("n did not pop")
	}
}

func TestEnterOnScriptEntryRunsBash(t *testing.T) {
	s, _ := newTestHome(t)
	send(s, key(tea.KeyDown))
	send(s, key(tea.KeyDown))
	send(s, key(tea.KeyEnter))
	msg := emitted(t, send(s, key(tea.KeyEnter)))
	run, ok := msg.(nav.Run)
	if !ok {
		t.Fatalf("got %T, want nav.Run", msg)
	}
	c := run.Cmd()
	if c.Args[0] != "bash" {
		t.Errorf("Args[0] = %q, want bash", c.Args[0])
	}
	want := filepath.Join(testRoot, "tools", "configs", "cursor.sh")
	if !slices.Contains(c.Args, want) {
		t.Errorf("args %v do not include %s", c.Args, want)
	}
}

func TestInstallPackagesPushesWizard(t *testing.T) {
	s, _ := newTestHome(t)
	send(s, key(tea.KeyEnter))
	if _, ok := emitted(t, send(s, key(tea.KeyEnter))).(nav.Push); !ok {
		t.Error("Install packages did not push a screen")
	}
}
