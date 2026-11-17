package main

import (
	"os"
	"path/filepath"
	"testing"

	"tui/internal/repo"
)

func TestParseCommand(t *testing.T) {
	tests := []struct {
		name   string
		args   []string
		want   string
		wantOK bool
	}{
		{"no args", nil, "menu", true},
		{"menu", []string{"menu"}, "menu", true},
		{"install", []string{"install"}, "install", true},
		{"config", []string{"config"}, "config", true},
		{"unknown", []string{"bogus"}, "bogus", false},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, ok := parseCommand(tt.args)
			if got != tt.want || ok != tt.wantOK {
				t.Fatalf("parseCommand(%q) = (%q, %v), want (%q, %v)", tt.args, got, ok, tt.want, tt.wantOK)
			}
		})
	}
}

func TestFindRootWalksUp(t *testing.T) {
	root := t.TempDir()
	nested := filepath.Join(root, "a", "b", "c")
	if err := os.MkdirAll(nested, 0755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(root, "config.json"), nil, 0644); err != nil {
		t.Fatal(err)
	}

	got, ok := repo.FindRoot(nested)
	if !ok {
		t.Fatal("repo.FindRoot did not find config.json")
	}
	if got != root {
		t.Fatalf("repo.FindRoot = %q, want %q", got, root)
	}
}

func TestFindRootMissing(t *testing.T) {
	root := t.TempDir()
	nested := filepath.Join(root, "a", "b")
	if err := os.MkdirAll(nested, 0755); err != nil {
		t.Fatal(err)
	}

	if _, ok := repo.FindRoot(nested); ok {
		t.Fatal("repo.FindRoot found config.json when none exists")
	}
}
