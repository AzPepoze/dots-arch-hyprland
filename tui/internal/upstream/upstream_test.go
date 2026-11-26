package upstream

import (
	"context"
	"errors"
	"os"
	"path/filepath"
	"reflect"
	"sync/atomic"
	"testing"
	"time"
)

const sampleManifest = `{
  "sources": [
    {
      "name": "end4-pC",
      "url": "https://github.com/pctrade/end4-pC",
      "branch": "main",
      "pinned": "fdbcc083bc524ee8ec14251916740892ec7676c5",
      "map": [{ "from": "", "to": "shell" }],
      "exclude": ["screenshots", "tests", ".github", "README*"]
    },
    {
      "name": "dots-hyprland",
      "url": "https://github.com/end-4/dots-hyprland",
      "branch": "main",
      "pinned": "21733c3ca7f4edc20faafedea844dc96002c6f7f",
      "map": [
        { "from": "dots/.config", "to": "dots/base/home/config" },
        { "from": "dots/.local", "to": "dots/base/home/local" }
      ],
      "exclude": ["dots/.config/quickshell"]
    }
  ]
}`

func writeManifest(t *testing.T, root, content string) {
	t.Helper()
	dir := filepath.Join(root, "upstream")
	if err := os.MkdirAll(dir, 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(dir, "UPSTREAM.json"), []byte(content), 0o644); err != nil {
		t.Fatal(err)
	}
}

func TestLoad(t *testing.T) {
	root := t.TempDir()
	writeManifest(t, root, sampleManifest)

	sources, err := Load(root)
	if err != nil {
		t.Fatalf("Load: %v", err)
	}
	if len(sources) != 2 {
		t.Fatalf("got %d sources, want 2", len(sources))
	}
	first := sources[0]
	if first.Name != "end4-pC" || first.Pinned != "fdbcc083bc524ee8ec14251916740892ec7676c5" {
		t.Errorf("first source = %+v", first)
	}
	if want := []Map{{From: "", To: "shell"}}; !reflect.DeepEqual(first.Map, want) {
		t.Errorf("first Map = %+v, want %+v", first.Map, want)
	}
	if want := []string{"screenshots", "tests", ".github", "README*"}; !reflect.DeepEqual(first.Exclude, want) {
		t.Errorf("first Exclude = %v, want %v", first.Exclude, want)
	}
	second := sources[1]
	if want := []Map{{From: "dots/.config", To: "dots/base/home/config"}, {From: "dots/.local", To: "dots/base/home/local"}}; !reflect.DeepEqual(second.Map, want) {
		t.Errorf("second Map = %+v, want %+v", second.Map, want)
	}
	if want := []string{"dots/.config/quickshell"}; !reflect.DeepEqual(second.Exclude, want) {
		t.Errorf("second Exclude = %v, want %v", second.Exclude, want)
	}
}

func TestLoadMissing(t *testing.T) {
	sources, err := Load(t.TempDir())
	if err != nil || sources != nil {
		t.Fatalf("Load missing = %v, %v; want nil, nil", sources, err)
	}
}

func TestLoadBadJSON(t *testing.T) {
	root := t.TempDir()
	writeManifest(t, root, "{not json")

	if _, err := Load(root); err == nil {
		t.Fatal("Load bad JSON: want error, got nil")
	}
}

// fakeRunner answers ls-remote from heads keyed by URL and fails for unknown URLs.
func fakeRunner(heads map[string]string, calls *atomic.Int32) Runner {
	return func(ctx context.Context, args ...string) (string, error) {
		calls.Add(1)
		if len(args) != 4 || args[0] != "git" || args[1] != "ls-remote" || args[3] != "refs/heads/main" {
			return "", errors.New("unexpected args")
		}
		head, ok := heads[args[2]]
		if !ok {
			return "", errors.New("offline")
		}
		return head + "\trefs/heads/main\n", nil
	}
}

func testSources() []Source {
	return []Source{
		{Name: "a", URL: "url-a", Branch: "main", Pinned: "old-a"},
		{Name: "b", URL: "url-b", Branch: "main", Pinned: "same-b"},
		{Name: "c", URL: "url-c", Branch: "main", Pinned: "pin-c"},
	}
}

func TestBehind(t *testing.T) {
	var calls atomic.Int32
	heads := map[string]string{
		"url-a": "new-a",
		"url-b": "same-b",
	}
	now := func() time.Time { return time.Date(2026, 11, 26, 0, 0, 0, 0, time.UTC) }

	got := Behind(context.Background(), testSources(), fakeRunner(heads, &calls), now, "")

	if want := []string{"a"}; !reflect.DeepEqual(got, want) {
		t.Errorf("Behind = %v, want %v", got, want)
	}
	if calls.Load() != 3 {
		t.Errorf("runner calls = %d, want 3", calls.Load())
	}
}

func TestBehindCache(t *testing.T) {
	cacheFile := filepath.Join(t.TempDir(), "cache", "upstream.json")
	clock := time.Date(2026, 11, 26, 0, 0, 0, 0, time.UTC)
	now := func() time.Time { return clock }
	sources := []Source{{Name: "a", URL: "url-a", Branch: "main", Pinned: "old-a"}}
	okHeads := map[string]string{"url-a": "new-a"}

	var okCalls atomic.Int32
	first := Behind(context.Background(), sources, fakeRunner(okHeads, &okCalls), now, cacheFile)
	if want := []string{"a"}; !reflect.DeepEqual(first, want) {
		t.Fatalf("first Behind = %v, want %v", first, want)
	}
	if _, err := os.Stat(cacheFile); err != nil {
		t.Fatalf("cache file not written: %v", err)
	}

	var failCalls atomic.Int32
	cached := Behind(context.Background(), sources, fakeRunner(nil, &failCalls), now, cacheFile)
	if want := []string{"a"}; !reflect.DeepEqual(cached, want) {
		t.Errorf("cached Behind = %v, want %v", cached, want)
	}
	if failCalls.Load() != 0 {
		t.Errorf("runner called %d times on fresh cache, want 0", failCalls.Load())
	}

	clock = clock.Add(7 * time.Hour)
	var staleCalls atomic.Int32
	stale := Behind(context.Background(), sources, fakeRunner(okHeads, &staleCalls), now, cacheFile)
	if want := []string{"a"}; !reflect.DeepEqual(stale, want) {
		t.Errorf("stale Behind = %v, want %v", stale, want)
	}
	if staleCalls.Load() != 1 {
		t.Errorf("runner calls after 7h = %d, want 1", staleCalls.Load())
	}
}
