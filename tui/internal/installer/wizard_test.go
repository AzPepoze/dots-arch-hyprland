package installer

import (
	"testing"

	tea "github.com/charmbracelet/bubbletea"

	"tui/internal/nav"
)

// keyMsg builds the key message for a key name used in these tests.
func keyMsg(key string) tea.KeyMsg {
	switch key {
	case "enter":
		return tea.KeyMsg{Type: tea.KeyEnter}
	case "esc":
		return tea.KeyMsg{Type: tea.KeyEsc}
	case "up":
		return tea.KeyMsg{Type: tea.KeyUp}
	case "down":
		return tea.KeyMsg{Type: tea.KeyDown}
	case " ":
		return tea.KeyMsg{Type: tea.KeySpace}
	}
	return tea.KeyMsg{Type: tea.KeyRunes, Runes: []rune(key)}
}

// press sends each key to the screen and returns the command from the last one.
func press(screen nav.Screen, keys ...string) tea.Cmd {
	var cmd tea.Cmd
	for _, key := range keys {
		_, cmd = screen.Update(keyMsg(key))
	}
	return cmd
}

func replaceMsg(t *testing.T, cmd tea.Cmd) nav.Replace {
	t.Helper()
	if cmd == nil {
		t.Fatal("command is nil, want nav.Replace")
	}
	rep, ok := cmd().(nav.Replace)
	if !ok {
		t.Fatalf("message is %T, want nav.Replace", cmd())
	}
	return rep
}

func TestWizardHardwareMovesToGPU(t *testing.T) {
	w := NewWizard(newTestRepo(t)).(*wizard)
	press(w, "enter")

	if w.step != WizardGPU {
		t.Errorf("step = %v, want WizardGPU", w.step)
	}
	if w.state.Hardware != 0 {
		t.Errorf("Hardware = %d, want 0", w.state.Hardware)
	}
}

func TestWizardAnswersReachSummary(t *testing.T) {
	w := NewWizard(newTestRepo(t)).(*wizard)
	press(w, "down", "enter", "down", "enter", "down", "enter")

	if w.step != WizardSummary {
		t.Fatalf("step = %v, want WizardSummary", w.step)
	}
	want := WizardState{Hardware: 1, GPU: 1, UseCase: 1}
	if w.state != want {
		t.Errorf("state = %+v, want %+v", w.state, want)
	}
}

func TestWizardBackReturnsToPreviousStep(t *testing.T) {
	w := NewWizard(newTestRepo(t)).(*wizard)
	press(w, "enter", "down", "b")

	if w.step != WizardHardware {
		t.Errorf("step = %v, want WizardHardware", w.step)
	}
	if w.cursor != 0 {
		t.Errorf("cursor = %d, want 0", w.cursor)
	}
}

func TestWizardCursorStaysInRange(t *testing.T) {
	w := NewWizard(newTestRepo(t)).(*wizard)
	press(w, "up")
	if w.cursor != 0 {
		t.Errorf("cursor after up = %d, want 0", w.cursor)
	}

	press(w, "down", "down", "down", "down")
	if want := len(hardwareOptions) - 1; w.cursor != want {
		t.Errorf("cursor after many downs = %d, want %d", w.cursor, want)
	}
}

func TestWizardSummaryOpensPresetPicker(t *testing.T) {
	w := NewWizard(newTestRepo(t)).(*wizard)
	cmd := press(w, "enter", "enter", "enter", "enter")

	rep := replaceMsg(t, cmd)
	p, ok := rep.Screen.(*picker)
	if !ok {
		t.Fatalf("screen is %T, want *picker", rep.Screen)
	}
	if !selectedFunc(p, "install_steam") {
		t.Error("gaming preset did not select install_steam")
	}
}

func TestWizardSkipOpensEmptyPicker(t *testing.T) {
	w := NewWizard(newTestRepo(t)).(*wizard)
	cmd := press(w, "down", "down", "enter")

	rep := replaceMsg(t, cmd)
	p, ok := rep.Screen.(*picker)
	if !ok {
		t.Fatalf("screen is %T, want *picker", rep.Screen)
	}
	for _, item := range allItems(p.boxes) {
		if item.IsSelected {
			t.Errorf("%s is selected after skip, want nothing selected", item.Func)
		}
	}
}

func TestWizardQuitKeys(t *testing.T) {
	for _, key := range []string{"q", "esc"} {
		w := NewWizard(newTestRepo(t)).(*wizard)
		cmd := press(w, key)
		if cmd == nil {
			t.Fatalf("%s: command is nil, want tea.Quit", key)
		}
		if _, ok := cmd().(tea.QuitMsg); !ok {
			t.Errorf("%s: message is %T, want tea.QuitMsg", key, cmd())
		}
	}
}

// selectedFunc reports whether the picker has the item with this function selected.
func selectedFunc(p *picker, fn string) bool {
	for _, item := range allItems(p.boxes) {
		if item.Func == fn {
			return item.IsSelected
		}
	}
	return false
}

func presetTestItems() []InstallItem {
	return []InstallItem{
		{Type: ItemTypeEssential, Func: "install_essential"},
		{Type: ItemTypeOptional, Func: "install_steam"},
		{Type: ItemTypeOptional, Func: "install_discord"},
		{Type: ItemTypeOptional, Func: "install_vscode"},
		{Type: ItemTypeOptional, Func: "install_detected_graphics_stack"},
		{Type: ItemTypeOptional, Func: "install_laptop_power_diagnostics"},
		{Type: ItemTypeOptional, Func: "install_other"},
	}
}

func TestPresetSelection(t *testing.T) {
	tests := []struct {
		name      string
		state     WizardState
		selection map[string]bool
	}{
		{
			name:  "gaming",
			state: WizardState{UseCase: 0, GPU: 0},
			selection: map[string]bool{
				"install_essential":                true,
				"install_steam":                    true,
				"install_discord":                  true,
				"install_vscode":                   false,
				"install_detected_graphics_stack":  true,
				"install_laptop_power_diagnostics": false,
				"install_other":                    false,
			},
		},
		{
			name:  "development",
			state: WizardState{UseCase: 1, GPU: 1},
			selection: map[string]bool{
				"install_essential":                true,
				"install_steam":                    false,
				"install_discord":                  false,
				"install_vscode":                   true,
				"install_detected_graphics_stack":  false,
				"install_laptop_power_diagnostics": false,
				"install_other":                    false,
			},
		},
		{
			name:  "general",
			state: WizardState{UseCase: 2, GPU: 0},
			selection: map[string]bool{
				"install_essential":                true,
				"install_steam":                    false,
				"install_discord":                  false,
				"install_vscode":                   false,
				"install_detected_graphics_stack":  true,
				"install_laptop_power_diagnostics": false,
				"install_other":                    false,
			},
		},
		{
			name:  "minimal",
			state: WizardState{UseCase: 3, GPU: 0},
			selection: map[string]bool{
				"install_essential":                true,
				"install_steam":                    false,
				"install_discord":                  false,
				"install_vscode":                   false,
				"install_detected_graphics_stack":  false,
				"install_laptop_power_diagnostics": false,
				"install_other":                    false,
			},
		},
		{
			name:  "skip",
			state: WizardState{Skip: true},
			selection: map[string]bool{
				"install_essential":                false,
				"install_steam":                    false,
				"install_discord":                  false,
				"install_vscode":                   false,
				"install_detected_graphics_stack":  false,
				"install_laptop_power_diagnostics": false,
				"install_other":                    false,
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := presetSelection(presetTestItems(), tt.state)
			for fn, want := range tt.selection {
				if got[fn] != want {
					t.Errorf("%s: selected = %v, want %v", fn, got[fn], want)
				}
			}
		})
	}
}
