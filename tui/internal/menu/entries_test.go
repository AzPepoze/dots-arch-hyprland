package menu

import (
	"os"
	"testing"

	"tui/internal/repo"
)

// realRepo finds the checkout this test runs in; config.json is local, so a fresh clone skips.
func realRepo(t *testing.T) repo.Repo {
	t.Helper()
	r, err := repo.Find()
	if err != nil {
		t.Skipf("no local config.json, skipping repo check: %v", err)
	}
	return r
}

func TestMenuTablesAreNotEmpty(t *testing.T) {
	r := realRepo(t)
	if len(mainOptions(r)) == 0 {
		t.Error("main menu table is empty")
	}
	if len(utilOptions(r)) == 0 {
		t.Error("utility menu table is empty")
	}
}

func TestMenuScriptsExist(t *testing.T) {
	r := realRepo(t)
	tables := map[string][]MenuOption{
		"main": mainOptions(r),
		"util": utilOptions(r),
	}
	for name, opts := range tables {
		for _, opt := range opts {
			if opt.Script == "" {
				continue
			}
			if _, err := os.Stat(opt.Script); err != nil {
				t.Errorf("%s menu %q: script missing: %v", name, opt.Text, err)
			}
		}
	}
}
