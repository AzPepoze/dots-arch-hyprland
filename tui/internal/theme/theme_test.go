package theme

import (
	"fmt"
	"math"
	"testing"

	"github.com/charmbracelet/lipgloss"
)

const (
	darkBase  = "#1E1E2E"
	lightBase = "#EFF1F5"
)

// relativeLuminance returns the WCAG relative luminance of a "#RRGGBB" colour.
func relativeLuminance(hex string) (float64, error) {
	var r, g, b int
	if _, err := fmt.Sscanf(hex, "#%02x%02x%02x", &r, &g, &b); err != nil {
		return 0, err
	}
	return 0.2126*linear(r) + 0.7152*linear(g) + 0.0722*linear(b), nil
}

func linear(channel int) float64 {
	v := float64(channel) / 255
	if v <= 0.03928 {
		return v / 12.92
	}
	return math.Pow((v+0.055)/1.055, 2.4)
}

// contrastRatio returns the WCAG contrast ratio between two "#RRGGBB" colours.
func contrastRatio(t *testing.T, a, b string) float64 {
	t.Helper()
	la, err := relativeLuminance(a)
	if err != nil {
		t.Fatalf("bad colour %q: %v", a, err)
	}
	lb, err := relativeLuminance(b)
	if err != nil {
		t.Fatalf("bad colour %q: %v", b, err)
	}
	if la < lb {
		la, lb = lb, la
	}
	return (la + 0.05) / (lb + 0.05)
}

func TestTextAndMutedContrast(t *testing.T) {
	tests := []struct {
		name  string
		color lipgloss.AdaptiveColor
	}{
		{"Text", Text},
		{"Muted", Muted},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := contrastRatio(t, tt.color.Dark, darkBase); got < 4.5 {
				t.Errorf("dark %s contrast = %.2f, want >= 4.5", tt.name, got)
			}
			if got := contrastRatio(t, tt.color.Light, lightBase); got < 4.5 {
				t.Errorf("light %s contrast = %.2f, want >= 4.5", tt.name, got)
			}
		})
	}
}
