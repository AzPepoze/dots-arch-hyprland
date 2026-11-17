package repo

import (
	"fmt"
	"os"
	"path/filepath"
)

const configFile = "config.json"

// Repo gives the paths of every location inside the dotfiles repo.
type Repo struct {
	root string
}

// New wraps an existing repo root directory.
func New(root string) Repo {
	return Repo{root: root}
}

// Find walks up from the working directory, then from the executable, to the repo root.
func Find() (Repo, error) {
	cwd, err := os.Getwd()
	if err != nil {
		return Repo{}, err
	}
	if root, ok := FindRoot(cwd); ok {
		return New(root), nil
	}

	if execPath, err := os.Executable(); err == nil {
		if root, ok := FindRoot(filepath.Dir(execPath)); ok {
			return New(root), nil
		}
	}
	return Repo{}, fmt.Errorf("could not find repo root directory containing %s", configFile)
}

// FindRoot returns the first directory at or above start that holds config.json.
func FindRoot(start string) (string, bool) {
	dir := start
	for {
		if _, err := os.Stat(filepath.Join(dir, configFile)); err == nil {
			return dir, true
		}
		parent := filepath.Dir(dir)
		if parent == dir {
			return "", false
		}
		dir = parent
	}
}

// Root returns the repo root directory.
func (r Repo) Root() string {
	return r.root
}

// Config returns the path of config.json.
func (r Repo) Config() string {
	return filepath.Join(r.root, configFile)
}

// InstallDir returns the folder of numbered install modules.
func (r Repo) InstallDir() string {
	return filepath.Join(r.root, "install")
}

// Install returns the path of one install module.
func (r Repo) Install(name string) string {
	return filepath.Join(r.InstallDir(), name)
}

// Tool returns the path of a script under tools/, such as "configs/cursor.sh".
func (r Repo) Tool(rel string) string {
	return filepath.Join(r.root, "tools", rel)
}

// DotsDir returns the folder that holds the dotfile trees.
func (r Repo) DotsDir() string {
	return filepath.Join(r.root, "dots")
}

// Dots returns the path of one dotfile tree, such as "pc" or "base".
func (r Repo) Dots(name string) string {
	return filepath.Join(r.DotsDir(), name)
}

// UpdateScript returns the path of update.sh at the repo root.
func (r Repo) UpdateScript() string {
	return filepath.Join(r.root, "update.sh")
}

// Lib returns lib/init.sh, the shared shell entry point.
func (r Repo) Lib() string {
	return filepath.Join(r.root, "lib", "init.sh")
}
