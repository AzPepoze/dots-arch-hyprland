package repo

import (
	"path/filepath"
	"testing"
)

func TestPaths(t *testing.T) {
	root := filepath.Join("/repo")
	r := New(root)

	tests := []struct {
		name string
		got  string
		want string
	}{
		{"Root", r.Root(), root},
		{"Config", r.Config(), filepath.Join(root, "config.json")},
		{"InstallDir", r.InstallDir(), filepath.Join(root, "install")},
		{"Install", r.Install("01-core.sh"), filepath.Join(root, "install", "01-core.sh")},
		{"Tool", r.Tool("configs/cursor.sh"), filepath.Join(root, "tools", "configs", "cursor.sh")},
		{"DotsDir", r.DotsDir(), filepath.Join(root, "dots")},
		{"Dots", r.Dots("pc"), filepath.Join(root, "dots", "pc")},
		{"UpdateScript", r.UpdateScript(), filepath.Join(root, "update.sh")},
		{"Lib", r.Lib(), filepath.Join(root, "lib", "init.sh")},
	}

	for _, tt := range tests {
		if tt.got != tt.want {
			t.Errorf("%s = %q, want %q", tt.name, tt.got, tt.want)
		}
	}
}
