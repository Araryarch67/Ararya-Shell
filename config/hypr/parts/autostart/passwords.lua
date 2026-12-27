-- Password questions without the shell. The shell asks itself; two at once get in each other's way
hl.on("hyprland.start", function()
    hl.exec_cmd("command -v qs >/dev/null || systemctl --user start hyprpolkitagent")
end)
