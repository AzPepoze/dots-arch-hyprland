package menu

import (
	"errors"
	"os"
	"strings"
	"testing"

	"tui/internal/repo"
	"tui/internal/ui"
)

// TestMain stops New from starting the real fastfetch in any test in this package.
func TestMain(m *testing.M) {
	fastfetchRunner = func() ([]byte, error) { return nil, errors.New("fastfetch is off in tests") }
	os.Exit(m.Run())
}

func fakeRunner(out string) sysinfoRunner {
	return func() ([]byte, error) { return []byte(out), nil }
}

func TestParseSysinfoKeepsAtMostSixNonEmptyLines(t *testing.T) {
	out := "   OS : CachyOS\n\nKernel : 7.3\nUptime : 2 hours\n\nCPU : i5\nGPU : RX 6600\nMemory : 10 GiB\nExtra : dropped\n"
	got := sysinfoLines(fakeRunner(out))
	if len(got) != sysinfoMaxLines {
		t.Fatalf("got %d lines, want %d: %q", len(got), sysinfoMaxLines, got)
	}
	if want := ui.Muted("OS:") + " CachyOS"; got[0] != want {
		t.Errorf("first line = %q, want %q", got[0], want)
	}
	for _, line := range got {
		if strings.TrimSpace(line) == "" {
			t.Errorf("empty line kept: %q", got)
		}
		if strings.Contains(line, "Extra") {
			t.Errorf("line past the limit kept: %q", line)
		}
	}
}

func TestSysinfoEmptyWhenRunFails(t *testing.T) {
	run := func() ([]byte, error) { return []byte("OS : CachyOS\n"), errors.New("not found") }
	if got := sysinfoLines(run); len(got) != 0 {
		t.Errorf("got %q, want no lines when the runner fails", got)
	}
}

func TestSysinfoEmptyWhenOutputBlank(t *testing.T) {
	if got := sysinfoLines(fakeRunner("\n  \n")); len(got) != 0 {
		t.Errorf("got %q, want no lines for blank output", got)
	}
}

func TestEmptySysinfoHidesPanel(t *testing.T) {
	h := &homeScreen{entries: Entries(repo.New(testRoot)), width: 80}
	hidden := h.View()
	if first := strings.Split(hidden, "\n")[0]; !strings.Contains(first, groupSetup) {
		t.Errorf("first row = %q, want the group tabs with no panel above", first)
	}

	h.sysinfo = []string{"OS: CachyOS", "CPU: i5"}
	shown := h.View()
	if extra := strings.Count(shown, "\n") - strings.Count(hidden, "\n"); extra != 3 {
		t.Errorf("panel adds %d lines, want 3 (two rows and a blank line)", extra)
	}
}
