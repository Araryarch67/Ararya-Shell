-- Tells systemd and D-Bus about this session, so portals find the screen
hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY DISPLAY PATH XDG_CURRENT_DESKTOP XDG_SESSION_TYPE HYPRLAND_INSTANCE_SIGNATURE QT_PLUGIN_PATH QT_QPA_PLATFORMTHEME XCURSOR_SIZE XCURSOR_THEME; systemctl --user try-restart xdg-desktop-portal-hyprland xdg-desktop-portal")
end)
