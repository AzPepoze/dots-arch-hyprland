package config

import (
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"

	tea "github.com/charmbracelet/bubbletea"

	"tui/internal/nav"
	"tui/internal/repo"
)

func newTestSettings(t *testing.T) (*settingsModel, repo.Repo) {
	t.Helper()
	r := repo.New(t.TempDir())
	m := NewSettings(r).(*settingsModel)
	m.SetSize(80, 24)
	return m, r
}

func keyMsg(key string) tea.KeyMsg {
	switch key {
	case "esc":
		return tea.KeyMsg{Type: tea.KeyEsc}
	case "enter":
		return tea.KeyMsg{Type: tea.KeyEnter}
	case "right":
		return tea.KeyMsg{Type: tea.KeyRight}
	case "left":
		return tea.KeyMsg{Type: tea.KeyLeft}
	case "down":
		return tea.KeyMsg{Type: tea.KeyDown}
	}
	return tea.KeyMsg{Type: tea.KeyRunes, Runes: []rune(key)}
}

func send(m *settingsModel, key string) tea.Cmd {
	_, cmd := m.Update(keyMsg(key))
	return cmd
}

func TestToggleMarksDirty(t *testing.T) {
	m, _ := newTestSettings(t)

	if strings.Contains(m.Title(), "*") {
		t.Fatal("clean screen should not show the dirty marker")
	}

	send(m, "enter")

	if !m.dirty() {
		t.Fatal("toggling ReplaceColor should make the model dirty")
	}
	if !strings.Contains(m.Title(), "Settings *") {
		t.Fatal("dirty screen should show the * marker in the title")
	}
}

func TestModelCyclesWithWrap(t *testing.T) {
	m, _ := newTestSettings(t)
	send(m, "down")

	want := []string{"pc", "desktop", "laptop"}
	for _, model := range want {
		send(m, "right")
		if m.cfg.Model != model {
			t.Fatalf("right: model = %q, want %q", m.cfg.Model, model)
		}
	}

	send(m, "left")
	if m.cfg.Model != "desktop" {
		t.Fatalf("left: model = %q, want %q", m.cfg.Model, "desktop")
	}
}

func TestSaveEmitsRunWithSkipFlags(t *testing.T) {
	m, r := newTestSettings(t)
	send(m, "enter")
	for range 3 {
		send(m, "down")
	}

	msg := send(m, "enter")()
	run, ok := msg.(nav.Run)
	if !ok {
		t.Fatalf("save emitted %T, want nav.Run", msg)
	}

	args := run.Cmd().Args
	if !slices.Equal(args[len(args)-2:], []string{"--skip-gpu", "--skip-cursor"}) {
		t.Fatalf("reload args = %v, want to end with --skip-gpu --skip-cursor", args)
	}
	if m.dirty() {
		t.Fatal("save should mark the snapshot clean")
	}
	if !slices.Contains(args, r.Tool("load_configs.sh")) {
		t.Fatalf("reload args = %v, want load_configs.sh", args)
	}
}

func TestEscOnCleanPops(t *testing.T) {
	m, _ := newTestSettings(t)

	msg := send(m, "esc")()
	if _, ok := msg.(nav.Pop); !ok {
		t.Fatalf("esc emitted %T, want nav.Pop", msg)
	}
}

func TestEscOnDirtyAsksBeforePop(t *testing.T) {
	m, _ := newTestSettings(t)
	send(m, "enter")

	if cmd := send(m, "esc"); cmd != nil {
		t.Fatal("esc on dirty screen should not emit a command")
	}
	if !m.confirming {
		t.Fatal("esc on dirty screen should show the discard confirm")
	}
	if !strings.Contains(m.View(), "Discard unsaved changes?") {
		t.Fatal("discard confirm is not drawn")
	}

	msg := send(m, "y")()
	if _, ok := msg.(nav.Pop); !ok {
		t.Fatalf("y emitted %T, want nav.Pop", msg)
	}
	if m.dirty() {
		t.Fatal("discard should restore the saved settings")
	}
}

func TestLoadSaveRoundTrip(t *testing.T) {
	r := repo.New(t.TempDir())
	if cfg := Load(r); cfg != (AppConfig{Model: "laptop"}) {
		t.Fatalf("missing config.json: got %+v, want defaults", cfg)
	}

	want := AppConfig{ReplaceColor: true, Model: "pc", RemoveBg: true}
	if err := Save(r, want); err != nil {
		t.Fatalf("Save: %v", err)
	}

	data, err := os.ReadFile(filepath.Join(r.Root(), "config.json"))
	if err != nil {
		t.Fatalf("read config.json: %v", err)
	}
	if !strings.Contains(string(data), "    \"model\": \"pc\"") {
		t.Fatalf("config.json is not four-space indented:\n%s", data)
	}

	if got := Load(r); got != want {
		t.Fatalf("Load = %+v, want %+v", got, want)
	}
}
