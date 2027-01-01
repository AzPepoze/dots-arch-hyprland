-- Custom Window Rules

-- Frosted settings window: opt out of the global no_blur default + lower
-- opacity so compositor blur shows through
hl.window_rule({ match = { title = "^(illogical-impulse Settings)$" }, no_blur = false })
hl.window_rule({ match = { title = "^(illogical-impulse Settings)$" }, opacity = "0.85 0.85 1.0" })

hl.window_rule({match = {class = "^(kitty)$"}, opacity = "0.80 0.80 1.0", no_blur = false})
hl.window_rule({match = {class = "(?i)^(tabby)$"}, no_blur = false})
hl.window_rule({match = {class = "^(org.kde.dolphin)$"}, opacity = "0.80 0.80 1.0", no_blur = false})

-- Float + pin pavucontrol-qt bottom-right (base only covers "pavucontrol" class)
hl.window_rule({match = {class = "^(pavucontrol-qt)$"}, float = true})
hl.window_rule({match = {class = "^(pavucontrol-qt)$"}, pin = true})
hl.window_rule({match = {class = "^(pavucontrol-qt)$"}, size = {"(monitor_w*0.36)", "(monitor_h*0.55)"}})
hl.window_rule({match = {class = "^(pavucontrol-qt)$"}, move = {"(monitor_w*0.63)", "(monitor_h*0.43)"}})

-- Float + center Mission Center
hl.window_rule({match = {class = "(?i).*missioncenter.*"}, float = true})
hl.window_rule({match = {class = "(?i).*missioncenter.*"}, size = {"(monitor_w*0.55)", "(monitor_h*0.60)"}})
hl.window_rule({match = {class = "(?i).*missioncenter.*"}, center = true})

-- Blur the full-screen notification history behind its see-through scrim
hl.layer_rule({ match = { namespace = "quickshell:notificationHistory" }, ignore_alpha = 0 })
hl.layer_rule({ match = { namespace = "quickshell:overview" }, blur = false })
-- Panels that fade in: blur would snap on once they pass ignore_alpha
hl.layer_rule({ match = { namespace = "quickshell:systemCenter" }, blur = false })
hl.layer_rule({ match = { namespace = "quickshell:appGrid" }, blur = false })
hl.layer_rule({ match = { namespace = "quickshell:aiFullscreen" }, blur = false })
-- Fullscreen AI stacks above the system center dashboard (both Overlay)
hl.layer_rule({ match = { namespace = "quickshell:aiFullscreen" }, order = 1 })

-- Session menu: fade in/out, solid with no blur (upstream sets no_anim)
hl.layer_rule({ match = { namespace = "quickshell:session" }, animation = "fade", no_anim = false, blur = false })

-- REAPER plays the PC keyboard only while its piano window is open: keep it open on a hidden workspace
hl.window_rule({match = {title = "^(Virtual MIDI Keyboard)$"}, workspace = "special:piano silent", no_initial_focus = true})

-- Float + center the screenshot editor
hl.window_rule({match = {class = "^(swappy)$"}, float = true})
hl.window_rule({match = {class = "^(swappy)$"}, size = {"(monitor_w*0.60)", "(monitor_h*0.70)"}})
hl.window_rule({match = {class = "^(swappy)$"}, center = true})
