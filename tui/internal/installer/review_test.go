package installer

import (
	"os"
	"strings"
	"testing"

	tea "github.com/charmbracelet/bubbletea"
	"github.com/charmbracelet/x/ansi"

	"tui/internal/nav"
)

func reviewTestBoxes() []GridBox {
	return []GridBox{
		{Title: "Core", Items: []InstallItem{
			{Text: "Install paru", Func: "install_paru", IsSelected: true},
			{Text: "Install flatpak", Func: "install_flatpak"},
		}},
		{Title: "Apps", Items: []InstallItem{
			{Text: "Install Steam", Func: "install_steam", IsSelected: true},
			{Text: "Install Discord", Func: "", IsSelected: true},
		}},
	}
}

func TestReviewListsSelectedItems(t *testing.T) {
	r := NewReview(newTestRepo(t), reviewTestBoxes())
	r.(nav.SizeScreen).SetSize(80, 24)

	view := ansi.Strip(r.View())
	for _, want := range []string{"Install paru", "Install Steam", "3 packages selected", "Runs with sudo and changes your system."} {
		if !strings.Contains(view, want) {
			t.Errorf("view does not contain %q", want)
		}
	}
	if strings.Contains(view, "Install flatpak") {
		t.Error("view lists an unselected item")
	}
}

func TestReviewEnterEmitsRun(t *testing.T) {
	r := NewReview(newTestRepo(t), reviewTestBoxes())
	_, cmd := r.Update(tea.KeyMsg{Type: tea.KeyEnter})

	run, ok := cmd().(nav.Run)
	if !ok {
		t.Fatalf("message is %T, want nav.Run", cmd())
	}
	if run.Title != "Install packages" {
		t.Errorf("Title = %q, want \"Install packages\"", run.Title)
	}

	c := run.Cmd()
	if len(c.Args) < 2 {
		t.Fatalf("command args = %v, want bash and a script path", c.Args)
	}
	path := c.Args[len(c.Args)-1]
	defer os.Remove(path)

	script, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(string(script), `run_command "install_paru"`) {
		t.Error("script does not run install_paru")
	}
	if strings.Contains(string(script), `run_command "install_flatpak"`) {
		t.Error("script runs an unselected item")
	}
}

func TestReviewEnterWithNothingSelectedEmitsNothing(t *testing.T) {
	boxes := []GridBox{{Title: "Core", Items: []InstallItem{{Text: "Install flatpak", Func: "install_flatpak"}}}}
	r := NewReview(newTestRepo(t), boxes)

	if _, cmd := r.Update(tea.KeyMsg{Type: tea.KeyEnter}); cmd != nil {
		t.Errorf("enter with nothing selected returned a command, want nil")
	}
}

func TestReviewBackPops(t *testing.T) {
	r := NewReview(newTestRepo(t), reviewTestBoxes())
	_, cmd := r.Update(tea.KeyMsg{Type: tea.KeyRunes, Runes: []rune("b")})

	if _, ok := cmd().(nav.Pop); !ok {
		t.Errorf("message is %T, want nav.Pop", cmd())
	}
}

func TestCommandsReturnsSelectedFuncsInOrder(t *testing.T) {
	boxes := append(reviewTestBoxes(), GridBox{Title: "Empty", Items: []InstallItem{{Func: "install_other"}}})

	got := Commands(boxes)
	want := []string{"install_paru", "install_steam"}
	if strings.Join(got, ",") != strings.Join(want, ",") {
		t.Errorf("Commands() = %v, want %v", got, want)
	}
}
