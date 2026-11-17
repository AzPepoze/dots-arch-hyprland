package menu

import (
	"os"
	"path/filepath"
	"testing"

	"tui/internal/repo"
)

const wantEntries = 20

// repoRoot walks up from the test directory to the checkout that holds config.example.json.
func repoRoot(t *testing.T) string {
	t.Helper()
	dir, err := os.Getwd()
	if err != nil {
		t.Fatal(err)
	}
	for {
		if _, err := os.Stat(filepath.Join(dir, "config.example.json")); err == nil {
			return dir
		}
		parent := filepath.Dir(dir)
		if parent == dir {
			t.Skip("config.example.json not found, skipping repo check")
		}
		dir = parent
	}
}

func TestEntriesCount(t *testing.T) {
	entries := Entries(repo.New(repoRoot(t)))
	if len(entries) != wantEntries {
		t.Errorf("got %d entries, want %d", len(entries), wantEntries)
	}
}

func TestEntryFieldsAreValid(t *testing.T) {
	validGroups := map[string]bool{groupSetup: true, groupMaintain: true, groupHardware: true, groupExtras: true}
	validOpens := map[string]bool{opensInstaller: true, opensSettings: true, "": true}
	validEffects := map[Effect]bool{EffectNone: true, EffectSystem: true, EffectReboot: true}

	for _, e := range Entries(repo.New(repoRoot(t))) {
		if !validGroups[e.Group] {
			t.Errorf("%q: unknown group %q", e.Title, e.Group)
		}
		if !validOpens[e.Opens] {
			t.Errorf("%q: unknown opens %q", e.Title, e.Opens)
		}
		if !validEffects[e.Effect] {
			t.Errorf("%q: unknown effect %d", e.Title, e.Effect)
		}
		if e.Summary == "" {
			t.Errorf("%q: empty summary", e.Title)
		}
	}
}

func TestEntryScriptsExist(t *testing.T) {
	root := repoRoot(t)
	for _, e := range Entries(repo.New(root)) {
		if e.Script == "" {
			continue
		}
		if _, err := os.Stat(e.Script); err != nil {
			t.Errorf("%q: script missing: %v", e.Title, err)
		}
	}
}
