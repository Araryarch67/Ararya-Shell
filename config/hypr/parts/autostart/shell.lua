-- The shell, started again if it dies. Without it waybar
hl.on("hyprland.start", function()
    hl.exec_cmd("if command -v qs >/dev/null; then ~/.config/quickshell/scripts/run.sh; else waybar; fi")
end)
