package upstream

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io/fs"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"sync"
	"time"
)

const (
	manifestName  = "UPSTREAM.json"
	lookupTimeout = 5 * time.Second
	cacheTTL      = 6 * time.Hour
)

// Map copies the files under From in an upstream repo to To in this repo.
type Map struct {
	From string `json:"from"`
	To   string `json:"to"`
}

// Source is one upstream repo pinned to a known commit.
type Source struct {
	Name    string   `json:"name"`
	URL     string   `json:"url"`
	Branch  string   `json:"branch"`
	Pinned  string   `json:"pinned"`
	Map     []Map    `json:"map"`
	Exclude []string `json:"exclude"`
}

type manifest struct {
	Sources []Source `json:"sources"`
}

// Load reads <root>/upstream/UPSTREAM.json. Missing file -> nil, nil.
func Load(root string) ([]Source, error) {
	data, err := os.ReadFile(filepath.Join(root, "upstream", manifestName))
	if errors.Is(err, fs.ErrNotExist) {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	var m manifest
	if err := json.Unmarshal(data, &m); err != nil {
		return nil, fmt.Errorf("parse %s: %w", manifestName, err)
	}
	return m.Sources, nil
}

// Runner runs a command and returns its stdout.
type Runner func(ctx context.Context, args ...string) (string, error)

type cacheEntry struct {
	Head string `json:"head"`
	At   string `json:"at"`
}

// Behind returns the names of sources whose remote branch head differs from Pinned.
// It runs `git ls-remote <url> refs/heads/<branch>` through run (args: "git","ls-remote",url,"refs/heads/"+branch).
// Each source is checked in parallel with a 5 second timeout per call.
// Offline or error: that source is NOT reported (no entry). Returns names in the original order.
// Results are cached in cacheFile (JSON map name -> {"head":sha,"at":RFC3339}) for 6 hours
// using now() for the clock. A fresh cache entry is used without calling run.
// If cacheFile is "" caching is disabled. A missing/corrupt cache file is treated as empty.
func Behind(ctx context.Context, sources []Source, run Runner, now func() time.Time, cacheFile string) []string {
	cache := readCache(cacheFile)
	at := now()

	heads := make([]string, len(sources))
	fetched := make([]bool, len(sources))
	var wg sync.WaitGroup
	for i, src := range sources {
		if head, ok := freshHead(cache[src.Name], at); ok {
			heads[i] = head
			continue
		}
		wg.Add(1)
		go func() {
			defer wg.Done()
			head, err := lookupHead(ctx, src, run)
			if err != nil {
				return
			}
			heads[i] = head
			fetched[i] = true
		}()
	}
	wg.Wait()

	next := map[string]cacheEntry{}
	var names []string
	dirty := false
	for i, src := range sources {
		if heads[i] == "" {
			continue
		}
		if fetched[i] {
			next[src.Name] = cacheEntry{Head: heads[i], At: at.Format(time.RFC3339)}
			dirty = true
		} else {
			next[src.Name] = cache[src.Name]
		}
		if heads[i] != src.Pinned {
			names = append(names, src.Name)
		}
	}
	if dirty && cacheFile != "" {
		writeCache(cacheFile, next)
	}
	return names
}

// lookupHead returns the sha at the head of the source's branch on its remote.
func lookupHead(ctx context.Context, src Source, run Runner) (string, error) {
	ctx, cancel := context.WithTimeout(ctx, lookupTimeout)
	defer cancel()
	out, err := run(ctx, "git", "ls-remote", src.URL, "refs/heads/"+src.Branch)
	if err != nil {
		return "", err
	}
	line, _, _ := strings.Cut(out, "\n")
	fields := strings.Fields(line)
	if len(fields) == 0 {
		return "", errors.New("empty ls-remote output")
	}
	return fields[0], nil
}

// freshHead returns the cached head when the entry is non-empty and younger than cacheTTL.
func freshHead(e cacheEntry, at time.Time) (string, bool) {
	if e.Head == "" {
		return "", false
	}
	t, err := time.Parse(time.RFC3339, e.At)
	if err != nil {
		return "", false
	}
	age := at.Sub(t)
	return e.Head, age >= 0 && age < cacheTTL
}

// readCache returns the cache entries, or an empty map when the file is missing or corrupt.
func readCache(path string) map[string]cacheEntry {
	if path == "" {
		return map[string]cacheEntry{}
	}
	data, err := os.ReadFile(path)
	if err != nil {
		return map[string]cacheEntry{}
	}
	var entries map[string]cacheEntry
	if err := json.Unmarshal(data, &entries); err != nil || entries == nil {
		return map[string]cacheEntry{}
	}
	return entries
}

// writeCache saves the cache entries. Failures are ignored: the cache is only an optimisation.
func writeCache(path string, entries map[string]cacheEntry) {
	data, err := json.MarshalIndent(entries, "", "  ")
	if err != nil {
		return
	}
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		return
	}
	_ = os.WriteFile(path, data, 0o644)
}

// DefaultRunner runs the real command with os/exec and returns trimmed stdout.
func DefaultRunner(ctx context.Context, args ...string) (string, error) {
	if len(args) == 0 {
		return "", errors.New("no command given")
	}
	out, err := exec.CommandContext(ctx, args[0], args[1:]...).Output()
	if err != nil {
		return "", err
	}
	return strings.TrimSpace(string(out)), nil
}

// CacheFile returns the cache path: $XDG_CACHE_HOME/az-arch-tui/upstream.json, or ~/.cache/... if unset.
// It returns "" when neither XDG_CACHE_HOME nor the home directory is known, which disables caching.
func CacheFile() string {
	base := os.Getenv("XDG_CACHE_HOME")
	if base == "" {
		home, err := os.UserHomeDir()
		if err != nil {
			return ""
		}
		base = filepath.Join(home, ".cache")
	}
	return filepath.Join(base, "az-arch-tui", "upstream.json")
}
