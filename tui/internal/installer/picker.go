package installer

import (
	"fmt"
	"strings"

	tea "github.com/charmbracelet/bubbletea"
	"github.com/charmbracelet/lipgloss"

	"tui/internal/nav"
	"tui/internal/repo"
	"tui/internal/theme"
	"tui/internal/ui"
)

const (
	// frameRows counts the rows ui.Frame uses besides the body: header, two rules and keys.
	frameRows       = 4
	categoryWidth   = 26
	paneGap         = 2
	descriptionRows = 4
)

type picker struct {
	r             repo.Repo
	boxes         []GridBox
	category      int
	cursors       []int
	width, height int
}

// NewPicker lists every package by category, with the state's preset applied.
func NewPicker(r repo.Repo, state WizardState) nav.Screen {
	boxes := groupByHeader(getInstallItems(r))
	selection := presetSelection(allItems(boxes), state)
	setSelected(boxes, func(item InstallItem) bool { return selection[item.Func] })
	return &picker{r: r, boxes: boxes, cursors: make([]int, len(boxes))}
}

func (p *picker) Init() tea.Cmd { return nil }

func (p *picker) Title() string {
	return fmt.Sprintf("Choose packages (%d selected)", p.selectedCount())
}

func (p *picker) Keys() []ui.KeyHint {
	return []ui.KeyHint{
		{Key: "up/down", Label: "item"},
		{Key: "left/right", Label: "category"},
		{Key: "space", Label: "toggle"},
		{Key: "a", Label: "all"},
		{Key: "n", Label: "none"},
		{Key: "e", Label: "essential"},
		{Key: "o", Label: "laptop"},
		{Key: "enter", Label: "review"},
		{Key: "esc", Label: "back"},
	}
}

func (p *picker) SetSize(width, height int) {
	p.width = width
	p.height = height
}

func (p *picker) Update(msg tea.Msg) (tea.Model, tea.Cmd) {
	key, ok := msg.(tea.KeyMsg)
	if !ok {
		return p, nil
	}
	return p.handleKey(key.String())
}

func (p *picker) handleKey(key string) (tea.Model, tea.Cmd) {
	switch key {
	case "up", "k":
		p.moveCursor(-1)
	case "down", "j":
		p.moveCursor(1)
	case "left", "h":
		p.switchCategory(-1)
	case "right", "l", "tab":
		p.switchCategory(1)
	case " ":
		p.toggleCurrent()
	case "enter":
		return p, p.reviewCmd()
	case "esc", "b":
		return p, popCmd()
	default:
		p.applyBulk(key)
	}
	return p, nil
}

func popCmd() tea.Cmd {
	return func() tea.Msg { return nav.Pop{} }
}

func (p *picker) reviewCmd() tea.Cmd {
	r, boxes := p.r, p.boxes
	return func() tea.Msg { return nav.Push{Screen: NewReview(r, boxes)} }
}

func (p *picker) applyBulk(key string) {
	if pred, ok := bulkPredicate(key); ok {
		setSelected(p.boxes, pred)
	}
}

func (p *picker) currentItems() []InstallItem {
	if p.category >= len(p.boxes) {
		return nil
	}
	return p.boxes[p.category].Items
}

func (p *picker) cursor() int {
	if p.category >= len(p.cursors) {
		return 0
	}
	return p.cursors[p.category]
}

func (p *picker) moveCursor(delta int) {
	items := p.currentItems()
	if len(items) == 0 {
		return
	}
	p.cursors[p.category] = min(max(p.cursor()+delta, 0), len(items)-1)
}

func (p *picker) switchCategory(delta int) {
	count := len(p.boxes)
	if count == 0 {
		return
	}
	p.category = (p.category + delta + count) % count
}

func (p *picker) toggleCurrent() {
	items := p.currentItems()
	cursor := p.cursor()
	if cursor < len(items) {
		items[cursor].IsSelected = !items[cursor].IsSelected
	}
}

func (p *picker) focusedItem() (InstallItem, bool) {
	items := p.currentItems()
	cursor := p.cursor()
	if cursor >= len(items) {
		return InstallItem{}, false
	}
	return items[cursor], true
}

func (p *picker) selectedCount() int {
	count := 0
	for _, box := range p.boxes {
		count += len(selectedItems(box.Items))
	}
	return count
}

func (p *picker) View() string {
	return p.renderBody()
}

func (p *picker) renderBody() string {
	bodyHeight := max(p.height-frameRows, 1)
	listWidth := max(p.width-categoryWidth-paneGap, 1)
	listRows := max(bodyHeight-descriptionRows-1, 1)

	right := lipgloss.JoinVertical(lipgloss.Left,
		p.renderItems(listWidth, listRows),
		"",
		p.renderDescription(listWidth),
	)
	return lipgloss.JoinHorizontal(lipgloss.Top,
		p.renderCategories(categoryWidth),
		strings.Repeat(" ", paneGap),
		right,
	)
}

func (p *picker) renderCategories(width int) string {
	lines := make([]string, 0, len(p.boxes))
	for i, box := range p.boxes {
		suffix := fmt.Sprintf(" %d/%d", len(selectedItems(box.Items)), len(box.Items))
		name := ui.Truncate(box.Title, max(width-2-lipgloss.Width(suffix), 0))
		lines = append(lines, ui.Row(i == p.category, name+suffix, theme.Electro))
	}
	return strings.Join(lines, "\n")
}

func (p *picker) renderItems(width, rows int) string {
	items := p.currentItems()
	cursor := p.cursor()
	start, end := visibleRange(len(items), cursor, rows)

	lines := make([]string, 0, rows)
	for i := start; i < end; i++ {
		lines = append(lines, itemRow(items[i], i == cursor, width))
	}
	for len(lines) < rows {
		lines = append(lines, "")
	}
	return strings.Join(lines, "\n")
}

// itemRow draws one checkbox row, cut to fit the width.
func itemRow(item InstallItem, active bool, width int) string {
	check := "[ ]"
	if item.IsSelected {
		check = "[x]"
	}
	textWidth := max(width-lipgloss.Width("> [ ] "), 0)
	return ui.Row(active, check+" "+ui.Truncate(item.Text, textWidth), theme.Electro)
}

func (p *picker) renderDescription(width int) string {
	text := ""
	if item, ok := p.focusedItem(); ok {
		text = ui.Heading(item.Text, theme.Warn) + "\n" + item.Description
	}
	return lipgloss.NewStyle().Width(width).Height(descriptionRows).Render(text)
}

// visibleRange returns the slice of items to show, centred on the cursor when the list overflows.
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
