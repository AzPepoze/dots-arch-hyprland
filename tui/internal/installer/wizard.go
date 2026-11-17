package installer

import (
	"fmt"
	"strings"

	tea "github.com/charmbracelet/bubbletea"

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
	{label: "Skip Wizard", subtitle: "Go directly to the package selection page"},
}

var gpuOptions = []wizardOption{
	{label: "Auto-detect", subtitle: "Installs maintained userspace packages for every detected GPU"},
	{label: "Skip", subtitle: "Leaves the current graphics packages unchanged"},
}

var useCaseOptions = buildUseCaseOptions()

var (
	hardwareLabels = optionLabels(hardwareOptions)
	gpuLabels      = optionLabels(gpuOptions)
	useCaseLabels  = optionLabels(useCaseOptions)
	wizardSteps    = []wizardStepDef{
		{title: "What type of system is this?", options: hardwareOptions},
		{title: "Install a detected GPU userspace stack?", options: gpuOptions},
		{title: "What is the primary use case?", options: useCaseOptions},
	}
	wizardOptionCounts = [3]int{len(hardwareOptions), len(gpuOptions), len(useCaseProfiles)}
	wizardStepNames    = []string{"Hardware", "GPU", "Use Case", "Summary"}
)

func buildUseCaseOptions() []wizardOption {
	options := make([]wizardOption, len(useCaseProfiles))
	for i, profile := range useCaseProfiles {
		options[i] = wizardOption{label: profile.label, subtitle: profile.subtitle}
	}
	return options
}

func optionLabels(options []wizardOption) []string {
	labels := make([]string, len(options))
	for i, option := range options {
		labels[i] = option.label
	}
	return labels
}

func (m InstallerModel) updateWizard(msg tea.KeyMsg) (tea.Model, tea.Cmd) {
	switch msg.String() {
	case "q", "ctrl+c", "esc":
		return m, tea.Quit

	case "up", "k":
		if m.wizardCursor > 0 {
			m.wizardCursor--
		}

	case "down", "j":
		step := int(m.wizardStep)
		if step < len(wizardOptionCounts) && m.wizardCursor < wizardOptionCounts[step]-1 {
			m.wizardCursor++
		}

	case "b":
		if m.wizardStep > WizardHardware {
			m.wizardStep--
			m.wizardCursor = 0
		}

	case "enter", " ":
		switch m.wizardStep {
		case WizardHardware:
			if m.wizardCursor == 2 {
				m.setSelected(func(InstallItem) bool { return false })
				m.stage = StageMainGrid
			} else {
				m.hardwareIdx = m.wizardCursor
				m.wizardStep = WizardGPU
				m.wizardCursor = 0
			}
		case WizardGPU:
			m.graphicsIdx = m.wizardCursor
			m.wizardStep = WizardUseCase
			m.wizardCursor = 0
		case WizardUseCase:
			m.useCaseIdx = m.wizardCursor
			m.wizardStep = WizardSummary
			m.wizardCursor = 0
		case WizardSummary:
			m.applyPreset()
			m.stage = StageMainGrid
		}
	}

	return m, nil
}

func (m InstallerModel) renderWizard() string {
	header := ui.TitleBox("✦  Az Arch Hyprland Setup Wizard", theme.Purple, 54)
	progress := m.renderProgress()

	if m.wizardStep == WizardSummary {
		return m.renderSummary(header, progress)
	}
	return m.renderStep(header, progress)
}

func (m InstallerModel) renderProgress() string {
	var dotParts []string
	for i, name := range wizardStepNames {
		var dot string
		switch {
		case i < int(m.wizardStep):
			dot = ui.Active("●")
		case i == int(m.wizardStep):
			dot = ui.Heading("▶", theme.Yellow)
		default:
			dot = ui.Muted("○")
		}
		dotParts = append(dotParts, dot+" "+ui.Muted(name))
	}
	return strings.Join(dotParts, "  ──  ")
}

func (m InstallerModel) renderSummary(header, progress string) string {
	summaryLines := []string{
		ui.Active("  ✔  Hardware :  ") + hardwareLabels[m.hardwareIdx],
		ui.Active("  ✔  GPU      :  ") + gpuLabels[m.graphicsIdx],
		ui.Active("  ✔  Use Case :  ") + useCaseLabels[m.useCaseIdx],
	}

	previewSection := "\n\n" + ui.Muted("  Optional packages included:") + "\n" + strings.Join(summaryPreview(m), "\n")

	bodyStr := ui.Heading("  Profile Summary", theme.Yellow) + "\n" +
		ui.Muted("  "+strings.Repeat("─", 46)) + "\n" +
		strings.Join(summaryLines, "\n") +
		previewSection + "\n" +
		ui.Muted("\n  + all essential packages always included")

	content := ui.Box(bodyStr, theme.Blue, 56, 1, 2)
	footer := ui.Muted("  Enter: open installer   b: go back   q: quit")
	return fmt.Sprintf("\n%s\n\n  %s\n\n%s\n\n%s\n", header, progress, content, footer)
}

// summaryPreview lists the packages the chosen answers will add.
func summaryPreview(m InstallerModel) []string {
	items := []string{"  • Install Session & Power Profile"}
	if m.graphicsIdx == 0 {
		items = append(items, "  • Install detected GPU userspace packages")
	}
	if m.useCaseIdx < len(useCaseProfiles) {
		items = append(items, useCaseProfiles[m.useCaseIdx].previewItems...)
	}
	return items
}

func (m InstallerModel) renderStep(header, progress string) string {
	step := wizardSteps[int(m.wizardStep)]
	stepLabel := fmt.Sprintf("Step %d of 3", int(m.wizardStep)+1)

	var optionLines []string
	for i, opt := range step.options {
		if i == m.wizardCursor {
			optionLines = append(optionLines, ui.Active("  ▶  "+opt.label))
		} else {
			optionLines = append(optionLines, ui.Muted("     "+opt.label))
		}
		optionLines = append(optionLines, ui.Hint("       "+opt.subtitle), "")
	}

	bodyStr := ui.Muted("  "+stepLabel) + "\n" +
		ui.Heading("  "+step.title, theme.Light) + "\n\n" +
		strings.Join(optionLines, "\n")

	content := ui.Box(bodyStr, theme.Purple, 56, 1, 2)
	footer := ui.Muted("  ↑↓ / jk: navigate   Enter: confirm   b: back   q: quit")
	return fmt.Sprintf("\n%s\n\n  %s\n\n%s\n\n%s\n", header, progress, content, footer)
}
