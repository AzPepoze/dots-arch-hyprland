package main

import (
	"os"
	"path/filepath"
	"testing"

	"tui/internal/repo"
)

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
