// Package menu holds the home screen: the tabs of groups and the entries they open.
package menu

import (
	"context"
	"strings"
	"time"

	tea "github.com/charmbracelet/bubbletea"
	"github.com/charmbracelet/lipgloss"

	"tui/internal/config"
	"tui/internal/installer"
	"tui/internal/nav"
	"tui/internal/repo"
	"tui/internal/theme"
	"tui/internal/ui"
	"tui/internal/upstream"
)

const (
	groupWidth     = 16
	gutterWidth    = 3
	updatesTimeout = 15 * time.Second
)

// updatesMsg carries the names of the upstream sources that are behind.
type updatesMsg struct {
	names []string
}

// groupOrder is the order of the group tabs.
var groupOrder = []string{groupSetup, groupMaintain, groupHardware, groupExtras}

// homeScreen is the start screen: the groups on the left, and the side menu of entries
// on the right once a group is selected. Up/down moves through groups until enter
// opens the side menu; esc goes back to the groups.
type homeScreen struct {
	r         repo.Repo
	entries   []Entry
	sysinfo   []string
	updates   []string
	group     int
	cursor    int
	inEntries bool
	finding   bool
	query     string
	width     int
}

// New returns the home screen. It runs fastfetch once, here, for the info panel.
func New(r repo.Repo) nav.Screen {
	return &homeScreen{r: r, entries: Entries(r), sysinfo: sysinfoLines(fastfetchRunner)}
}

func (h *homeScreen) Init() tea.Cmd {
	return checkUpdates(h.r.Root())
}

// checkUpdates finds the upstream sources that are behind. It is silent when the sources do not load.
func checkUpdates(root string) tea.Cmd {
	return func() tea.Msg {
		sources, err := upstream.Load(root)
		if err != nil {
			return updatesMsg{}
		}
		ctx, cancel := context.WithTimeout(context.Background(), updatesTimeout)
		defer cancel()
		return updatesMsg{names: upstream.Behind(ctx, sources, upstream.DefaultRunner, time.Now, upstream.CacheFile())}
	}
}

func (h *homeScreen) Update(msg tea.Msg) (tea.Model, tea.Cmd) {
	if update, ok := msg.(updatesMsg); ok {
		h.updates = update.names
		return h, nil
	}
	key, ok := msg.(tea.KeyMsg)
	if !ok {
		return h, nil
	}
	if h.finding {
		return h, h.updateFind(key)
	}
	return h, h.updateBrowse(key)
}

func (h *homeScreen) View() string {
	if !h.showEntries() {
		return h.infoPanel() + h.groupColumn()
	}
	right := lipgloss.NewStyle().Width(h.entryWidth()).Render(h.entryColumn())
	columns := lipgloss.JoinHorizontal(lipgloss.Top, h.groupColumn(), strings.Repeat(" ", gutterWidth), right)
	return h.infoPanel() + columns
}

// showEntries reports whether the side menu is open: a group is selected or a find is running.
func (h *homeScreen) showEntries() bool {
	return h.inEntries || h.finding
}

func (h *homeScreen) Title() string {
	return "Home"
}

func (h *homeScreen) Keys() []ui.KeyHint {
	if h.finding {
		return []ui.KeyHint{{Key: "find", Label: h.query + "_"}, {Key: "enter", Label: "keep"}, {Key: "esc", Label: "clear"}}
	}
	if h.inEntries {
		return []ui.KeyHint{
			{Key: "up/down", Label: "move"},
			{Key: "enter", Label: "open"},
			{Key: "esc", Label: "back"},
			{Key: "/", Label: "find"},
			{Key: "q", Label: "quit"},
		}
	}
	return []ui.KeyHint{
		{Key: "up/down", Label: "move"},
		{Key: "enter", Label: "select"},
		{Key: "/", Label: "find"},
		{Key: "q", Label: "quit"},
	}
}

func (h *homeScreen) SetSize(w, _ int) {
	h.width = w
}

func (h *homeScreen) updateBrowse(key tea.KeyMsg) tea.Cmd {
	switch key.String() {
	case "q":
		return tea.Quit
	case "up", "k":
		h.step(-1)
	case "down", "j":
		h.step(1)
	case "enter":
		if !h.inEntries {
			h.selectGroup()
			return nil
		}
		return h.open()
	case "/":
		h.finding = true
		h.inEntries = true
	case "esc":
		h.clearFind()
		h.inEntries = false
	}
	return nil
}

func (h *homeScreen) updateFind(key tea.KeyMsg) tea.Cmd {
	switch key.String() {
	case "esc":
		h.clearFind()
		h.inEntries = false
	case "enter":
		h.finding = false
	case "backspace":
		h.setQuery(trimLastRune(h.query))
	case "up":
		h.move(-1)
	case "down":
		h.move(1)
	default:
		if text, ok := typedText(key); ok {
			h.setQuery(h.query + text)
		}
	}
	return nil
}

// move shifts the cursor by delta and keeps it inside the visible entries.
func (h *homeScreen) move(delta int) {
	last := len(h.visible()) - 1
	h.cursor = min(max(h.cursor+delta, 0), max(last, 0))
}

// step moves the entry cursor when the side menu is open, and the group cursor otherwise.
func (h *homeScreen) step(delta int) {
	if h.inEntries {
		h.move(delta)
		return
	}
	h.group = min(max(h.group+delta, 0), len(groupOrder)-1)
}

// selectGroup opens the side menu for the current group.
func (h *homeScreen) selectGroup() {
	h.inEntries = true
	h.cursor = 0
}

func (h *homeScreen) clearFind() {
	h.finding = false
	h.setQuery("")
}

func (h *homeScreen) setQuery(query string) {
	h.query = query
	h.cursor = 0
}

// visible returns the entries of the current group, or every match while a find is set.
func (h *homeScreen) visible() []Entry {
	if h.query != "" {
		return filterEntries(h.entries, h.query)
	}
	return entriesIn(h.entries, groupOrder[h.group])
}

func (h *homeScreen) selected() (Entry, bool) {
	list := h.visible()
	if h.cursor >= len(list) {
		return Entry{}, false
	}
	return list[h.cursor], true
}

// open returns the command for the selected entry, or nil when nothing is selected.
func (h *homeScreen) open() tea.Cmd {
	entry, ok := h.selected()
	if !ok {
		return nil
	}
	switch {
	case entry.Opens == opensInstaller:
		return pushCmd(installer.NewWizard(h.r))
	case entry.Opens == opensSettings:
		return pushCmd(config.NewSettings(h.r))
	case entry.Confirm:
		return pushCmd(newConfirm(entry))
	}
	return runCmd(entry)
}

func (h *homeScreen) entryWidth() int {
	return max(h.width-groupWidth-gutterWidth, 0)
}

// infoPanel lists the update notice, then the system info rows, and a blank line under them. It is empty when there are none.
func (h *homeScreen) infoPanel() string {
	lines := h.infoLines()
	if len(lines) == 0 {
		return ""
	}
	rows := make([]string, 0, len(lines))
	for _, line := range lines {
		rows = append(rows, ui.Truncate(line, h.width))
	}
	return strings.Join(rows, "\n") + "\n\n"
}

// infoLines returns the update notice, when a source is behind, followed by the system info rows.
func (h *homeScreen) infoLines() []string {
	var lines []string
	if len(h.updates) > 0 {
		lines = append(lines, ui.Muted("Updates: "+strings.Join(h.updates, ", ")))
	}
	return append(lines, h.sysinfo...)
}

func (h *homeScreen) groupColumn() string {
	rows := make([]string, 0, len(groupOrder))
	for i, name := range groupOrder {
		rows = append(rows, ui.Row(i == h.group, name, theme.Electro))
	}
	return lipgloss.NewStyle().Width(groupWidth).Render(strings.Join(rows, "\n"))
}

// entryColumn lists the visible entries and the detail of the selected one.
func (h *homeScreen) entryColumn() string {
	list := h.visible()
	if len(list) == 0 {
		return ui.Muted("No matches")
	}
	rows := make([]string, 0, len(list))
	for i, entry := range list {
		rows = append(rows, ui.Row(i == h.cursor, entry.Title, theme.Electro))
	}
	return strings.Join(rows, "\n") + "\n\n" + h.detail()
}

// detail is the summary of the selected entry and its effect.
func (h *homeScreen) detail() string {
	entry, ok := h.selected()
	if !ok {
		return ""
	}
	lines := []string{entry.Summary}
	if text := entry.Effect.Text(); text != "" {
		lines = append(lines, text)
	}
	return strings.Join(lines, "\n")
}

func pushCmd(s nav.Screen) tea.Cmd {
	return func() tea.Msg { return nav.Push{Screen: s} }
}

// typedText returns the text a key types, if it types any.
func typedText(key tea.KeyMsg) (string, bool) {
	switch key.Type {
	case tea.KeySpace:
		return " ", true
	case tea.KeyRunes:
		return string(key.Runes), true
	}
	return "", false
}

func trimLastRune(s string) string {
	runes := []rune(s)
	if len(runes) == 0 {
		return s
	}
	return string(runes[:len(runes)-1])
}
