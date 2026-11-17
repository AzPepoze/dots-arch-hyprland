package installer

import (
	"fmt"
	"os"
	"strings"
	"testing"

	"tui/internal/repo"
)

func newTestRepo(t *testing.T, modules ...string) repo.Repo {
	t.Helper()
	r := repo.New(t.TempDir())
	if err := os.MkdirAll(r.InstallDir(), 0755); err != nil {
		t.Fatal(err)
	}
	for _, name := range modules {
		if err := os.WriteFile(r.Install(name), nil, 0644); err != nil {
			t.Fatal(err)
		}
	}
	return r
}

func TestGenerateInstallScript(t *testing.T) {
	r := newTestRepo(t, "01-core.sh")

	commands := []string{"install_paru", "bash /tmp/load_configs.sh"}
	script := generateInstallScript(r, commands)

	if !strings.Contains(script, "source "+r.Lib()) {
		t.Errorf("script does not source lib/init.sh: %q", script)
	}

	for _, command := range commands {
		call := fmt.Sprintf("run_command %q", command)
		if !strings.Contains(script, call) {
			t.Errorf("script does not contain %q", call)
		}
	}
}

func TestGenerateInstallScriptSourcesModulesInOrder(t *testing.T) {
	r := newTestRepo(t, "03-system.sh", "01-core.sh", "02-package_management.sh", "notes.txt")

	script := generateInstallScript(r, nil)

	want := []string{
		"source " + r.Lib(),
		"source " + r.Install("01-core.sh"),
		"source " + r.Install("02-package_management.sh"),
		"source " + r.Install("03-system.sh"),
	}
	lastIndex := -1
	for _, line := range want {
		idx := strings.Index(script, line)
		if idx < 0 {
			t.Fatalf("script does not contain %q", line)
		}
		if idx < lastIndex {
			t.Fatalf("%q is sourced out of order", line)
		}
		lastIndex = idx
	}
	if strings.Contains(script, "notes.txt") {
		t.Error("script sources a non-.sh file")
	}
}
