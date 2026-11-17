package installer

// WizardState holds the wizard answers. Skip opens the picker with nothing selected.
type WizardState struct {
	Hardware int
	GPU      int
	UseCase  int
	Skip     bool
}

// minimalUseCase is the index of the "Minimal" profile, which selects nothing optional.
const minimalUseCase = 3

type useCaseProfile struct {
	label        string
	subtitle     string
	functions    map[string]bool
	previewItems []string
}

var useCaseProfiles = []useCaseProfile{
	{
		label:    "Gaming",
		subtitle: "Adds Steam, Discord, Vencord, Wallpaper Engine",
		functions: map[string]bool{
			"install_steam":                true,
			"install_discord":              true,
			"install_vencord":              true,
			"install_wallpaper_engine":     true,
			"install_wallpaper_engine_gui": true,
		},
		previewItems: []string{
			"Install Steam",
			"Install Discord + Vencord",
			"Install Linux Wallpaper Engine",
		},
	},
	{
		label:    "Development",
		subtitle: "Adds npm, pnpm, bun, VS Code, Git Credential Manager",
		functions: map[string]bool{
			"install_npm":                     true,
			"install_pnpm":                    true,
			"install_bun":                     true,
			"install_vscode":                  true,
			"setup_git_credential_management": true,
		},
		previewItems: []string{
			"Install VS Code",
			"Install npm, pnpm, bun",
			"Setup Git Credential Management",
		},
	},
	{
		label:    "General / daily",
		subtitle: "Essentials + common apps, nothing extra",
	},
	{
		label:    "Minimal",
		subtitle: "Essential packages only, nothing optional",
	},
}

// presetSelection maps each item's Func to whether the answers select it.
func presetSelection(items []InstallItem, state WizardState) map[string]bool {
	selection := make(map[string]bool, len(items))
	for _, item := range items {
		selection[item.Func] = presetSelected(item, state)
	}
	return selection
}

func presetSelected(item InstallItem, state WizardState) bool {
	switch {
	case state.Skip:
		return false
	case item.Type == ItemTypeEssential:
		return true
	case state.UseCase == minimalUseCase:
		return false
	case item.Func == "install_detected_graphics_stack":
		return state.GPU == 0
	case item.Func == "install_laptop_power_diagnostics":
		return false
	case state.UseCase < len(useCaseProfiles):
		return useCaseProfiles[state.UseCase].functions[item.Func]
	default:
		return false
	}
}
