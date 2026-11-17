package config

import (
	"encoding/json"
	"io/fs"
	"os"
	"slices"

	"tui/internal/logger"
	"tui/internal/repo"
	"tui/internal/runner"
)

type AppConfig struct {
	ReplaceColor bool   `json:"replace_end4_color_to_catpuccin"`
	Model        string `json:"model"`
	RemoveBg     bool   `json:"remove_end4_background"`
}

var defaultModels = []string{"laptop", "pc", "desktop"}

// Load reads config.json and falls back to defaults for missing values.
func Load(r repo.Repo) AppConfig {
	cfg := AppConfig{
		ReplaceColor: false,
		Model:        "laptop",
		RemoveBg:     false,
	}

	if data, err := os.ReadFile(r.Config()); err == nil {
		_ = json.Unmarshal(data, &cfg)
	}
	return cfg
}

// Save writes config.json with four-space indentation.
func Save(r repo.Repo, cfg AppConfig) error {
	data, err := json.MarshalIndent(cfg, "", "    ")
	if err != nil {
		return err
	}
	return os.WriteFile(r.Config(), data, 0644)
}

// ModelOptions lists the default models plus any extra dotfile trees.
func ModelOptions(r repo.Repo) []string {
	models := slices.Clone(defaultModels)
	entries, err := os.ReadDir(r.DotsDir())
	if err != nil {
		return models
	}

	for _, entry := range entries {
		if isModelDir(entry) && !slices.Contains(models, entry.Name()) {
			models = append(models, entry.Name())
		}
	}
	return models
}

func isModelDir(entry fs.DirEntry) bool {
	return entry.IsDir() && entry.Name() != "base" && entry.Name() != "post-install"
}

// Run opens the editor, then saves and reloads the dotfiles when the user saves.
func Run(r repo.Repo) error {
	m, err := runForm(r)
	if err != nil {
		return err
	}

	if m.saved {
		if err := Save(r, m.config); err != nil {
			return err
		}
		logger.Success("config", "Configuration saved successfully! Reloading dotfiles...")
		return runner.Bash(r.Tool("load_configs.sh"), "--skip-gpu", "--skip-cursor").Run()
	}

	return nil
}
