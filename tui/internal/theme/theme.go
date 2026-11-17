package theme

import "github.com/charmbracelet/lipgloss"

// Catppuccin tokens: Mocha on dark terminals, Latte on light ones.
var (
	Text    = lipgloss.AdaptiveColor{Dark: "#CDD6F4", Light: "#4C4F69"}
	Muted   = lipgloss.AdaptiveColor{Dark: "#9399B2", Light: "#5C5F77"}
	Surface = lipgloss.AdaptiveColor{Dark: "#313244", Light: "#CCD0DA"}
	Electro = lipgloss.AdaptiveColor{Dark: "#CBA6F7", Light: "#8839EF"}
	Ok      = lipgloss.AdaptiveColor{Dark: "#A6E3A1", Light: "#40A02B"}
	Warn    = lipgloss.AdaptiveColor{Dark: "#F9E2AF", Light: "#DF8E1D"}
	Danger  = lipgloss.AdaptiveColor{Dark: "#F38BA8", Light: "#D20F39"}
)

// Deprecated: old names kept until the callers are migrated. Use the tokens above.
var (
	Blue   = Electro
	Green  = Ok
	Grey   = Muted
	Purple = Electro
	Red    = Danger
	Cyan   = Electro
	Yellow = Warn
	Light  = Text
)
