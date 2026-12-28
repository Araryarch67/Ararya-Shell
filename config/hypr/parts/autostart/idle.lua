-- Dims, locks and sleeps when nobody is here
hl.on("hyprland.start", function()
    hl.exec_cmd("cd ~/.config/hypr && { [ -e idle-data.conf ] || : > idle-data.conf; }; exec hypridle")
end)
