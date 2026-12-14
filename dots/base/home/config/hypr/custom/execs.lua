hl.on("hyprland.start", function ()
    hl.exec_cmd("bash ~/dots-arch-hyprland/hypr/startup.sh")
    -- Upstream execs.lua forces Bibata 24; re-apply the theme/size from cursor.lua
    hl.exec_cmd("sh -c 'hyprctl setcursor \"${XCURSOR_THEME:-Bibata-Modern-Classic}\" \"${XCURSOR_SIZE:-24}\"'")
end)
