-- Wi-Fi and Bluetooth are in the shell, so their tray programs only run when there is no shell
hl.on("hyprland.start", function()
    hl.exec_cmd("command -v qs >/dev/null || { nm-applet --indicator & blueman-applet; }")
end)
