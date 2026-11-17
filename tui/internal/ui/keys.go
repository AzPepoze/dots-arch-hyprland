package ui

import "strings"

// KeyHint is one key and what it does, shown in the key bar.
type KeyHint struct {
	Key   string
	Label string
}

// KeyBar renders the hints as "key label" pairs, two spaces apart.
func KeyBar(hints ...KeyHint) string {
	parts := make([]string, 0, len(hints))
	for _, h := range hints {
		parts = append(parts, h.Key+" "+h.Label)
	}
	return Muted(strings.Join(parts, "  "))
}
