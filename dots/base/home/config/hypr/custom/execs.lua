hl.on("hyprland.start", function ()
    hl.exec_cmd("bash ~/dots-arch-hyprland/hypr/startup.sh")
    -- Upstream execs.lua forces Bibata 24; re-apply the theme/size from cursor.lua
    -- XWayland/Wine read Xcursor.* from the X resource db, which nothing loads by default
    hl.exec_cmd("sh -c '[ -f \"$HOME/.Xresources\" ] && xrdb -merge \"$HOME/.Xresources\"'")
    -- execs run in parallel; wait so this lands after upstream's setcursor
    hl.exec_cmd("sh -c 'sleep 2; hyprctl setcursor \"${XCURSOR_THEME:-Bibata-Modern-Classic}\" \"${XCURSOR_SIZE:-24}\"'")
end)
