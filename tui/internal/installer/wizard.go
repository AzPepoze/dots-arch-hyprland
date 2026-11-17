package installer

import (
	"fmt"
	"strings"

	tea "github.com/charmbracelet/bubbletea"

	"tui/internal/nav"
	"tui/internal/repo"
	"tui/internal/theme"
	"tui/internal/ui"
)

type WizardStep int

const (
	WizardHardware WizardStep = iota
	WizardGPU
	WizardUseCase
	WizardSummary
)

// skipWizardOption is the index of "Skip wizard" in the hardware step.
const skipWizardOption = 2

type wizardOption struct {
	label    string
	subtitle string
}

type wizardStepDef struct {
	title   string
	options []wizardOption
}

var hardwareOptions = []wizardOption{
	{label: "PC / Desktop", subtitle: "Optimized for stationary performance"},
	{label: "Laptop", subtitle: "Enables laptop-specific configurations"},
	{label: "Skip wizard", subtitle: "Go directly to the package selection page"},
}

var gpuOptions = []wizardOption{
	{label: "Auto-detect", subtitle: "Installs maintained userspace packages for every detected GPU"},
	{label: "Skip", subtitle: "Leaves the current graphics packages unchanged"},
}

var useCaseOptions = buildUseCaseOptions()

var wizardSteps = []wizardStepDef{
	{title: "What type of system is this?", options: hardwareOptions},
	{title: "Install a detected GPU userspace stack?", options: gpuOptions},
	{title: "What is the primary use case?", options: useCaseOptions},
}

var wizardStepNames = []string{"Hardware", "GPU", "Use case", "Summary"}

type wizard struct {
	r             repo.Repo
	step          WizardStep
	cursor        int
	state         WizardState
	width, height int
}

// NewWizard starts the setup wizard. Its last step opens the package picker.
func NewWizard(r repo.Repo) nav.Screen {
	return &wizard{r: r}
}

func buildUseCaseOptions() []wizardOption {
	options := make([]wizardOption, len(useCaseProfiles))
	for i, profile := range useCaseProfiles {
		options[i] = wizardOption{label: profile.label, subtitle: profile.subtitle}
	}
	return options
}

func (w *wizard) Init() tea.Cmd { return nil }

func (w *wizard) Title() string { return "Setup wizard" }

func (w *wizard) Keys() []ui.KeyHint {
	if w.step == WizardSummary {
		return []ui.KeyHint{{Key: "enter", Label: "open packages"}, {Key: "b", Label: "back"}, {Key: "q/esc", Label: "quit"}}
	}
	return []ui.KeyHint{{Key: "up/down", Label: "move"}, {Key: "enter", Label: "choose"}, {Key: "b", Label: "back"}, {Key: "q/esc", Label: "quit"}}
}

func (w *wizard) SetSize(width, height int) {
	w.width = width
	w.height = height
}

func (w *wizard) Update(msg tea.Msg) (tea.Model, tea.Cmd) {
	key, ok := msg.(tea.KeyMsg)
	if !ok {
		return w, nil
	}
	return w.handleKey(key.String())
}

func (w *wizard) handleKey(key string) (tea.Model, tea.Cmd) {
	switch key {
	case "q", "esc":
		return w, tea.Quit
	case "up", "k":
		w.moveCursor(-1)
	case "down", "j":
		w.moveCursor(1)
	case "b":
		w.back()
	case "enter", " ":
		return w, w.choose()
	}
	return w, nil
}

// choose records the focused option and moves on. It returns a command only when the wizard ends.
func (w *wizard) choose() tea.Cmd {
	switch w.step {
	case WizardHardware:
		if w.cursor == skipWizardOption {
			return replaceWith(NewPicker(w.r, WizardState{Skip: true}))
		}
		w.state.Hardware = w.cursor
	case WizardGPU:
		w.state.GPU = w.cursor
	case WizardUseCase:
		w.state.UseCase = w.cursor
	case WizardSummary:
		return replaceWith(NewPicker(w.r, w.state))
	}
	w.advance()
	return nil
}

func replaceWith(screen nav.Screen) tea.Cmd {
	return func() tea.Msg { return nav.Replace{Screen: screen} }
}

func (w *wizard) advance() {
	if w.step < WizardSummary {
		w.step++
		w.cursor = 0
	}
}

func (w *wizard) back() {
	if w.step > WizardHardware {
		w.step--
		w.cursor = 0
	}
}

func (w *wizard) moveCursor(delta int) {
	count := w.optionCount()
	if count == 0 {
		return
	}
	w.cursor = min(max(w.cursor+delta, 0), count-1)
}

func (w *wizard) optionCount() int {
	if w.step == WizardSummary {
		return 0
	}
	return len(wizardSteps[w.step].options)
}

func (w *wizard) View() string {
	return w.renderProgress() + "\n\n" + w.renderBody()
}

func (w *wizard) renderProgress() string {
	var parts []string
	for i, name := range wizardStepNames {
		var dot string
		switch {
		case i < int(w.step):
			dot = ui.Active("●")
		case i == int(w.step):
			dot = ui.Heading("▶", theme.Warn)
		default:
			dot = ui.Muted("○")
		}
		parts = append(parts, dot+" "+ui.Muted(name))
	}
	return strings.Join(parts, "  ──  ")
}

func (w *wizard) renderBody() string {
	if w.step == WizardSummary {
		return w.renderSummary()
	}
	return w.renderStep()
}

func (w *wizard) renderStep() string {
	step := wizardSteps[w.step]
	rows := []string{
		ui.Muted(fmt.Sprintf("Step %d of 3", int(w.step)+1)),
		ui.Heading(step.title, theme.Text),
		"",
	}
	for i, opt := range step.options {
		rows = append(rows, ui.Row(i == w.cursor, opt.label, theme.Electro), "    "+ui.Hint(opt.subtitle), "")
	}
	return strings.Join(rows, "\n")
}

func (w *wizard) renderSummary() string {
	rows := []string{
		ui.Heading("Your answers", theme.Text),
		"",
		summaryLine("Hardware", hardwareOptions[w.state.Hardware].label),
		summaryLine("GPU", gpuOptions[w.state.GPU].label),
		summaryLine("Use case", useCaseOptions[w.state.UseCase].label),
		"",
		ui.Muted("Optional packages included:"),
	}
	for _, item := range summaryPreview(w.state) {
		rows = append(rows, "  ● "+item)
	}
	rows = append(rows, "", ui.Muted("All essential packages are always included."))
	return strings.Join(rows, "\n")
}

func summaryLine(name, value string) string {
	return ui.Heading("✓", theme.Ok) + " " + name + ": " + value
}

// summaryPreview lists the packages the chosen answers will add.
func summaryPreview(state WizardState) []string {
	items := []string{"Install Session & Power Profile"}
	if state.GPU == 0 {
		items = append(items, "Install detected GPU userspace packages")
	}
	if state.UseCase < len(useCaseProfiles) {
		items = append(items, useCaseProfiles[state.UseCase].previewItems...)
	}
	return items
}
