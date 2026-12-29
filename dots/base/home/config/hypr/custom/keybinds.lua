require("hyprland.lib")

-- Saved by toggle_workspace_mod.sh, outside the repo so loading configs keeps the choice
local function read_workspace_mod()
    local file = io.open(os.getenv("HOME") .. "/.local/state/hypr/workspace_mod", "r")
    if not file then
        return "SUPER"
    end
    local saved_mod = file:read("l")
    file:close()
    return saved_mod == "ALT" and "ALT" or "SUPER"
end

local mod = read_workspace_mod()
local archSetupRoot = "$HOME/dots-arch-hyprland"
local hyprScripts = archSetupRoot .. "/hypr/keybinds"
local utilScripts = archSetupRoot .. "/tools/utils"

-------------------------------------------------------
-- Removed Upstream Keys
-------------------------------------------------------
-- First in this file: unbind drops every bind on the key, so the binds below stay.
hl.unbind("SUPER + W") -- browser
hl.unbind("SUPER + C") -- code editor
hl.unbind("SUPER + A") -- left sidebar
hl.unbind("SUPER + Q") -- close window

-------------------------------------------------------
-- Release Guard
-------------------------------------------------------
-- Any Super+key cancels the "Super alone" overview toggle on release.
-- Non-consuming, so the key's own bind still runs.
local release_interrupt = hl.dsp.global("quickshell:searchToggleReleaseInterrupt")
local guarded_keys = {}
for code = string.byte("A"), string.byte("Z") do
    table.insert(guarded_keys, string.char(code))
end
for code = string.byte("0"), string.byte("9") do
    table.insert(guarded_keys, string.char(code))
end
for _, key in ipairs(guarded_keys) do
    hl.bind("SUPER + " .. key, release_interrupt, { non_consuming = true })
end

-------------------------------------------------------
-- App Launcher
-------------------------------------------------------
hl.bind("SUPER + A", hl.dsp.global("quickshell:appGridToggle"), { description = "App: App grid" })
hl.bind("SUPER + Semicolon", hl.dsp.global("quickshell:overviewEmojiToggle"), { description = "Utilities: Emoji Picker" })
hl.bind("CTRL + SUPER + V", hl.dsp.exec_cmd("pavucontrol-qt || pavucontrol"), { description = "App: Volume Mixer" })

-------------------------------------------------------
-- Custom Scripts
-------------------------------------------------------
hl.bind("CTRL + ALT + F", hl.dsp.exec_cmd("bash " .. hyprScripts .. "/zoom_to_fit.sh"), { description = "Custom: Zoom to fit" })
hl.bind("ALT + Q", hl.dsp.exec_cmd("bash " .. hyprScripts .. "/mixer.sh"), { description = "Custom: Mixer" })
hl.bind("CTRL + ALT + Slash", hl.dsp.exec_cmd(hyprScripts .. "/toggle_workspace_mod.sh"), { description = "Custom: Toggle Workspace Mod" })
hl.bind("CTRL + ALT + Period", hl.dsp.exec_cmd(hyprScripts .. "/toggle_hover_to_focus.sh"), { description = "Custom: Toggle Hover to Focus" })

-------------------------------------------------------
-- Utilities & Screenshots
-------------------------------------------------------
hl.bind("SUPER + Q", hl.dsp.global("quickshell:regionQr"), { description = "Utilities: QR Code Scanner" })
hl.bind("Print", hl.dsp.global("quickshell:regionScreenshot"), { description = "Utilities: Screen snip" })
hl.bind("SUPER + Print", hl.dsp.exec_cmd("mkdir -p $(xdg-user-dir PICTURES)/Screenshots && FILE=$(xdg-user-dir PICTURES)/Screenshots/Screenshot_$(date +'%Y-%m-%d_%H-%M-%S').png && grim \"$FILE\" && wl-copy < \"$FILE\" && notify-send \"Screenshot Saved\" \"Image saved to $FILE\""), { description = "Utilities: Capture screen" })

-------------------------------------------------------
-- Shell / Bar
-------------------------------------------------------
hl.bind("SUPER + SHIFT + W", hl.dsp.exec_cmd(hyprScripts .. "/toggle_bar_autohide.sh"), { description = "Shell: Toggle bar auto-hide" })
hl.bind("SUPER + escape", hl.dsp.global("quickshell:settingsToggle"), { description = "Toggle settings" })

-------------------------------------------------------
-- System / Keyboard
-------------------------------------------------------
hl.bind("ALT + Shift_L", hl.dsp.exec_cmd("hyprctl switchxkblayout main next"), { locked = true, description = "System: Switch Keyboard Layout" })
hl.bind("SHIFT + Alt_L", hl.dsp.exec_cmd("hyprctl switchxkblayout main next"), { locked = true })
hl.bind("SHIFT + CTRL + D", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_SOURCE@ toggle"), { description = "System: Toggle Mic Mute" })

-------------------------------------------------------
-- Close / Kill Window
-------------------------------------------------------
hl.bind(mod .. " + C", hl.dsp.window.close(), { description = "Window: Close" })
hl.bind(mod .. " + F4", hl.dsp.window.close(), { description = "Window: Close" })
hl.bind("SUPER + F4", hl.dsp.exec_cmd("bash " .. utilScripts .. "/force_kill_active.sh"), { description = "Window: Force kill active" })

-------------------------------------------------------
-- Focus Window
-------------------------------------------------------
hl.bind(mod .. " + Left", hl.dsp.focus({ direction = "l" }))
hl.bind(mod .. " + Right", hl.dsp.focus({ direction = "r" }))
hl.bind(mod .. " + Up", hl.dsp.focus({ direction = "u" }))
hl.bind(mod .. " + Down", hl.dsp.focus({ direction = "d" }))

-------------------------------------------------------
-- Move Window
-------------------------------------------------------
hl.bind(mod .. " + SHIFT + Left", hl.dsp.window.move({ direction = "l" }))
hl.bind(mod .. " + SHIFT + Right", hl.dsp.window.move({ direction = "r" }))
hl.bind(mod .. " + SHIFT + Up", hl.dsp.window.move({ direction = "u" }))
hl.bind(mod .. " + SHIFT + Down", hl.dsp.window.move({ direction = "d" }))

-------------------------------------------------------
-- Window State
-------------------------------------------------------
hl.bind(mod .. " + W", hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }), { description = "Window: Toggle Maximized" })
hl.bind(mod .. " + F", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }), { description = "Window: Toggle Fullscreen" })
hl.bind(mod .. " + SHIFT + Z", function()
    hl.dispatch(hl.dsp.window.float({ action = "toggle" }))
    hl.dispatch(hl.dsp.window.pin())
end, { description = "Window: Toggle Float + Pin" })
-- Disabled: float toggle crashes Hyprland 0.57.2 (dwindle movedTarget assert, 2026-12-08). Uncomment after the fix lands.
-- hl.bind(mod .. " + SHIFT + CTRL + Z", hl.dsp.window.float({ action = "toggle" }), { description = "Window: Toggle Float" })

-------------------------------------------------------
-- Cycle Windows & Groups
-------------------------------------------------------
local FULLSCREEN_MODES = { [1] = "maximized", [2] = "fullscreen" }

local function active_fullscreen_mode()
    local window = hl.get_active_window()
    if not window or not window.workspace.has_fullscreen then
        return nil
    end
    return FULLSCREEN_MODES[window.workspace.fullscreen_mode]
end

local function active_tab_group()
    local window = hl.get_active_window()
    local group = window and window.group
    if group and group.size > 1 then
        return group
    end
    return nil
end

local function focus_next_tab_or_window()
    local group = active_tab_group()
    if group and group.current_index < group.size then
        hl.dispatch(hl.dsp.group.next())
        return
    end

    hl.dispatch(hl.dsp.window.cycle_next())
    if active_tab_group() then
        hl.dispatch(hl.dsp.group.active({ index = 1 }))
    end
end

local function focus_next_window()
    local mode = active_fullscreen_mode()
    focus_next_tab_or_window()
    hl.dispatch(hl.dsp.window.bring_to_top())
    if mode then
        hl.dispatch(hl.dsp.window.fullscreen({ mode = mode, action = "set" }))
    end
end

hl.bind("ALT + Tab", focus_next_window, { description = "Window: Next in workspace" })
hl.bind("SUPER + W", hl.dsp.group.toggle(), { description = "Window: Toggle Group" })

-------------------------------------------------------
-- Switch Workspaces & Move Windows
-------------------------------------------------------
for i = 1, 10 do
    local key = tostring(i % 10)
    hl.bind(mod .. " + " .. key, function()
        hl.dispatch(hl.dsp.focus({ workspace = tostring(i) }))
    end, { description = "Workspace: Focus " .. i })

    -- Move to workspace (follow)
    hl.bind(mod .. " + SHIFT + " .. key, function()
        hl.dispatch(hl.dsp.window.move({ workspace = tostring(i) }))
    end, { description = "Window: Send to workspace " .. i })

    -- Move to workspace (silent)
    hl.bind(mod .. " + CTRL + " .. key, function()
        hl.dispatch(hl.dsp.window.move({ workspace = tostring(i), follow = false }))
    end)
end

-------------------------------------------------------
-- Workspace Navigation (Win + Arrow)
-------------------------------------------------------
hl.bind("SUPER + Left", hl.dsp.focus({ workspace = "r-1" }), { description = "Workspace: Previous (Left)" })
hl.bind("SUPER + Right", hl.dsp.focus({ workspace = "r+1" }), { description = "Workspace: Next (Right)" })

-------------------------------------------------------
-- Special Workspace (Scratchpad)
-------------------------------------------------------
hl.bind(mod .. " + S", hl.dsp.workspace.toggle_special("special"), { description = "Workspace: Toggle Scratchpad" })
hl.bind(mod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:special" }), { description = "Window: Send to Scratchpad" })
hl.bind("CTRL + SHIFT + S", hl.dsp.window.move({ workspace = "special:special", follow = false }), { description = "Window: Send to Scratchpad (Silent)" })

-------------------------------------------------------
-- Mouse & Hold Binds
-------------------------------------------------------
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })
hl.bind(mod .. " + Z", hl.dsp.window.drag(), { mouse = true, description = "Window: Hold to Move" })
hl.bind(mod .. " + X", hl.dsp.window.resize(), { mouse = true, description = "Window: Hold to Resize" })

-- Super+G opens the system center instead of upstream's widget overlay
hl.unbind("SUPER + G")
hl.bind("SUPER + G", hl.dsp.global("quickshell:systemCenterToggle"), { description = "Shell: Toggle system center" })
-- In Win mode, Super+C closes the window
if mod == "ALT" then
    hl.bind("SUPER + C", hl.dsp.global("quickshell:systemCenterCalendarToggle"), { description = "Shell: Toggle full screen calendar" })
end
hl.bind("SUPER + H", hl.dsp.global("quickshell:aiBarToggle"), { description = "Shell: Toggle AI bar" })
