package installer

import (
	"fmt"
	"os/exec"
	"strings"

	tea "github.com/charmbracelet/bubbletea"

	"tui/internal/nav"
	"tui/internal/repo"
	"tui/internal/runner"
	"tui/internal/theme"
	"tui/internal/ui"
)

type review struct {
	r             repo.Repo
	boxes         []GridBox
	width, height int
}

// NewReview lists the selected items by category and runs them on enter.
func NewReview(r repo.Repo, boxes []GridBox) nav.Screen {
	return &review{r: r, boxes: selectedBoxes(boxes)}
}

// selectedBoxes keeps only the selected items, grouped by category.
func selectedBoxes(boxes []GridBox) []GridBox {
	var selected []GridBox
	for _, box := range boxes {
		items := selectedItems(box.Items)
		if len(items) > 0 {
			selected = append(selected, GridBox{Title: box.Title, Items: items})
		}
	}
	return selected
}

func (v *review) Init() tea.Cmd { return nil }

func (v *review) Title() string { return "Review" }

func (v *review) Keys() []ui.KeyHint {
	return []ui.KeyHint{{Key: "enter", Label: "install"}, {Key: "b", Label: "back"}}
}

func (v *review) SetSize(width, height int) {
	v.width = width
	v.height = height
}

func (v *review) Update(msg tea.Msg) (tea.Model, tea.Cmd) {
	key, ok := msg.(tea.KeyMsg)
	if !ok {
		return v, nil
	}
	switch key.String() {
	case "enter":
		return v, v.installCmd()
	case "b", "esc":
		return v, popCmd()
	}
	return v, nil
}

// installCmd does nothing when no package is selected.
func (v *review) installCmd() tea.Cmd {
	if countItems(v.boxes) == 0 {
		return nil
	}
	run := installRun(v.r, v.boxes)
	return func() tea.Msg { return run }
}

func countItems(boxes []GridBox) int {
	count := 0
	for _, box := range boxes {
		count += len(box.Items)
	}
	return count
}

func installRun(r repo.Repo, boxes []GridBox) nav.Run {
	commands := Commands(boxes)
	return nav.Run{
		Title: "Install packages",
		Cmd:   func() *exec.Cmd { return installCommand(r, commands) },
	}
}

func installCommand(r repo.Repo, commands []string) *exec.Cmd {
	path, err := writeScript(generateInstallScript(r, commands))
	if err != nil {
		return failedCommand(err)
	}
	return runner.Bash(path)
}

func (v *review) View() string {
	return v.renderBody()
}

func (v *review) renderBody() string {
	count := countItems(v.boxes)
	if count == 0 {
		return ui.Muted("Nothing is selected. Go back and choose packages.")
	}

	rows := []string{
		ui.Heading(fmt.Sprintf("%d packages selected", count), theme.Text),
		ui.Heading("Runs with sudo and changes your system.", theme.Warn),
		"",
	}
	for _, box := range v.boxes {
		rows = append(rows, ui.Heading(box.Title, theme.Electro))
		for _, item := range box.Items {
			rows = append(rows, "  ● "+item.Text)
		}
		rows = append(rows, "")
	}
	return strings.Join(rows, "\n")
}
