package ui

import (
	"strings"
	"testing"

	"github.com/charmbracelet/lipgloss"
	"github.com/charmbracelet/x/ansi"
)

const longBody = "This is a long body line that keeps going well past the end of any reasonable terminal width so it has to be cut."

func longFrame(width, height int) string {
	var lines []string
	for i := 0; i < 100; i++ {
		lines = append(lines, longBody)
	}
	return Frame(FrameParts{
		Width:  width,
		Height: height,
		Header: "Header",
		Body:   strings.Join(lines, "\n"),
		Keys:   KeyBar(KeyHint{Key: "enter", Label: "open"}, KeyHint{Key: "q", Label: "quit"}),
	})
}

func TestFrameTooSmall(t *testing.T) {
	got := Frame(FrameParts{Width: 59, Height: 30, Header: "x"})
	want := TooSmall(59, 30)
	if got != want {
		t.Errorf("Frame(59 wide) = %q, want %q", got, want)
	}
	if !strings.Contains(got, "at least 60x18") {
		t.Errorf("TooSmall text missing minimum size: %q", got)
	}
}

func TestFrameHeight(t *testing.T) {
	for _, width := range []int{60, 80, 120} {
		out := longFrame(width, 24)
		if got := strings.Count(out, "\n") + 1; got != 24 {
			t.Errorf("width %d: line count = %d, want 24", width, got)
		}
	}
}

func TestFrameWidth(t *testing.T) {
	for _, width := range []int{60, 80, 120} {
		out := longFrame(width, 24)
		for i, line := range strings.Split(out, "\n") {
			if w := lipgloss.Width(line); w > width {
				t.Errorf("width %d: line %d is %d columns wide", width, i, w)
			}
		}
	}
}

func TestTruncateNeverExceedsWidth(t *testing.T) {
	for _, width := range []int{1, 5, 20} {
		got := Truncate(longBody, width)
		if w := ansi.StringWidth(got); w > width {
			t.Errorf("Truncate width %d gave %d columns: %q", width, w, got)
		}
	}
}

func TestPillStates(t *testing.T) {
	if got := ansi.Strip(Pill(true)); got != "on" {
		t.Errorf("Pill(true) = %q, want \"on\"", got)
	}
	if got := ansi.Strip(Pill(false)); got != "off" {
		t.Errorf("Pill(false) = %q, want \"off\"", got)
	}
}
