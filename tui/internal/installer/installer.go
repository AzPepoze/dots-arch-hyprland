package installer

import (
	"fmt"
	"strings"

	tea "github.com/charmbracelet/bubbletea"
	"github.com/charmbracelet/lipgloss"

	"tui/internal/repo"
	"tui/internal/theme"
	"tui/internal/ui"
)

type InstallerStage int

const (
	StageSetupWizard InstallerStage = iota
	StageMainGrid
)

type GridBox struct {
	Title string
	Items []InstallItem
}

type InstallerModel struct {
	boxes        []GridBox
	activeBox    int
	cursors      []int
	width        int
	finished     bool
	selectedCmd  []string
	stage        InstallerStage
	wizardStep   WizardStep
	wizardCursor int
	hardwareIdx  int
	graphicsIdx  int
	useCaseIdx   int
}

func NewInstallerModel(r repo.Repo) InstallerModel {
	boxes := groupByHeader(getInstallItems(r))
	return InstallerModel{
		boxes:   boxes,
		cursors: make([]int, len(boxes)),
		width:   90,
		stage:   StageSetupWizard,
	}
}

// groupByHeader splits the flat catalog into one grid box per header row.
func groupByHeader(items []InstallItem) []GridBox {
	var boxes []GridBox
	for _, item := range items {
		if item.IsHeader {
			boxes = append(boxes, GridBox{Title: strings.Trim(item.Text, "- ")})
			continue
		}
		if len(boxes) > 0 {
			last := len(boxes) - 1
			boxes[last].Items = append(boxes[last].Items, item)
		}
	}
	return boxes
}

func (m InstallerModel) Init() tea.Cmd {
	return nil
}

func (m InstallerModel) Update(msg tea.Msg) (tea.Model, tea.Cmd) {
	switch msg := msg.(type) {
	case tea.KeyMsg:
		if m.stage == StageSetupWizard {
			return m.updateWizard(msg)
		}
		return m.updateGrid(msg)
	case tea.WindowSizeMsg:
		m.width = msg.Width
	}
	return m, nil
}

func (m InstallerModel) updateGrid(msg tea.KeyMsg) (tea.Model, tea.Cmd) {
	switch msg.String() {
	case "q", "ctrl+c", "esc":
		return m, tea.Quit
	case "left", "h", "right", "l", "up", "k", "down", "j":
		m.navigate(msg.String())
	case " ":
		m.toggleCurrent()
	case "a", "n", "e", "o":
		m.bulkSelect(msg.String())
	case "enter":
		commands := m.collectCommands()
		if len(commands) > 0 {
			m.selectedCmd = commands
			m.finished = true
			return m, tea.Quit
		}
	}
	return m, nil
}

func (m *InstallerModel) navigate(key string) {
	switch key {
	case "left", "h":
		m.activeBox = (m.activeBox - 1 + len(m.boxes)) % len(m.boxes)
	case "right", "l":
		m.activeBox = (m.activeBox + 1) % len(m.boxes)
	case "up", "k":
		if m.cursors[m.activeBox] > 0 {
			m.cursors[m.activeBox]--
			return
		}
		switch m.activeBox {
		case 1:
			m.activeBox = 0
			if len(m.boxes[0].Items) > 0 {
				m.cursors[0] = len(m.boxes[0].Items) - 1
			}
		case 3:
			m.activeBox = 2
			if len(m.boxes[2].Items) > 0 {
				m.cursors[2] = len(m.boxes[2].Items) - 1
			}
		}
	case "down", "j":
		itemsLen := len(m.boxes[m.activeBox].Items)
		if m.cursors[m.activeBox] < itemsLen-1 {
			m.cursors[m.activeBox]++
			return
		}
		switch m.activeBox {
		case 0:
			m.activeBox = 1
			m.cursors[1] = 0
		case 2:
			m.activeBox = 3
			m.cursors[3] = 0
		}
	}
}

func (m *InstallerModel) toggleCurrent() {
	idx := m.cursors[m.activeBox]
	if len(m.boxes[m.activeBox].Items) > 0 {
		m.boxes[m.activeBox].Items[idx].IsSelected = !m.boxes[m.activeBox].Items[idx].IsSelected
	}
}

func (m InstallerModel) View() string {
	if m.finished {
		return "Starting installation process...\n"
	}
	if m.stage == StageSetupWizard {
		return m.renderWizard()
	}

	title := ui.Title("Az Arch Hyprland Package Installer", theme.Cyan)

	usableWidth := max(m.width-8, 70)
	colsCount := columnCount(m.width)
	colWidth := usableWidth / colsCount

	renderedBoxes := make([]string, 0, len(m.boxes))
	for bIdx := range m.boxes {
		renderedBoxes = append(renderedBoxes, m.renderBox(bIdx, colsCount, colWidth))
	}

	finalLayout := layoutColumns(renderedBoxes, colsCount)
	descriptionBox := m.renderDescription(usableWidth)

	footer := ui.Hint("arrows or hjkl: navigate grid/items | space: toggle | a: all | n: none | e: essential | o: laptop | enter: install | q: quit")

	return fmt.Sprintf("\n%s\n\n%s\n\n%s\n\n%s\n", title, finalLayout, descriptionBox, footer)
}

// columnCount picks how many grid columns fit the terminal width.
func columnCount(width int) int {
	switch {
	case width >= 110:
		return 3
	case width >= 75:
		return 2
	default:
		return 1
	}
}

func (m InstallerModel) renderBox(bIdx, colsCount, colWidth int) string {
	box := m.boxes[bIdx]
	isFocused := bIdx == m.activeBox
	activeCursor := m.cursors[bIdx]

	boxHeight := 6
	if bIdx == 4 && colsCount == 3 {
		boxHeight = 15
	}

	start, end := visibleRange(len(box.Items), activeCursor, boxHeight)

	var listStrings []string
	for i := start; i < end; i++ {
		listStrings = append(listStrings, itemLine(box.Items[i], i == activeCursor && isFocused, colWidth))
	}
	for len(listStrings) < boxHeight {
		listStrings = append(listStrings, "")
	}

	content := lipgloss.JoinVertical(lipgloss.Left, listStrings...)

	borderColor := theme.Surface
	if isFocused {
		borderColor = theme.Green
	}

	return ui.Box(fmt.Sprintf("%s\n%s", ui.Heading(box.Title, theme.Blue), content), borderColor, colWidth-2, 0, 1)
}

// visibleRange returns the slice of items to show, centred on the cursor when the box overflows.
func visibleRange(total, cursor, visible int) (int, int) {
	if total <= visible {
		return 0, total
	}
	start := max(cursor-visible/2, 0)
	end := start + visible
	if end > total {
		end = total
		start = end - visible
	}
	return start, end
}

func itemLine(item InstallItem, active bool, colWidth int) string {
	checkStr := "[ ]"
	if item.IsSelected {
		checkStr = "[x]"
	}

	line := fmt.Sprintf("%s%s %s", ui.Cursor(active), checkStr, item.Text)

	maxTextWidth := colWidth - 8
	if len(line) > maxTextWidth && maxTextWidth > 10 {
		line = line[:maxTextWidth] + "..."
	}

	if active {
		return ui.Active(line)
	}
	return line
}

func layoutColumns(renderedBoxes []string, colsCount int) string {
	switch colsCount {
	case 3:
		col1 := lipgloss.JoinVertical(lipgloss.Left, renderedBoxes[0], renderedBoxes[1])
		col2 := lipgloss.JoinVertical(lipgloss.Left, renderedBoxes[2], renderedBoxes[3])
		col3 := renderedBoxes[4]
		return lipgloss.JoinHorizontal(lipgloss.Top, col1, col2, col3)
	case 2:
		col1 := lipgloss.JoinVertical(lipgloss.Left, renderedBoxes[0], renderedBoxes[1], renderedBoxes[2])
		col2 := lipgloss.JoinVertical(lipgloss.Left, renderedBoxes[3], renderedBoxes[4])
		return lipgloss.JoinHorizontal(lipgloss.Top, col1, col2)
	default:
		return lipgloss.JoinVertical(lipgloss.Left, renderedBoxes[0], renderedBoxes[1], renderedBoxes[2], renderedBoxes[3], renderedBoxes[4])
	}
}

func (m InstallerModel) renderDescription(usableWidth int) string {
	return ui.Box(m.activeDescription(), theme.Purple, usableWidth, 0, 1)
}

// activeDescription returns "name: description" for the focused item, or empty text.
func (m InstallerModel) activeDescription() string {
	items := m.boxes[m.activeBox].Items
	cursor := m.cursors[m.activeBox]
	if cursor >= len(items) {
		return ""
	}
	item := items[cursor]
	return fmt.Sprintf("%s: %s", ui.Heading(item.Text, theme.Yellow), item.Description)
}
