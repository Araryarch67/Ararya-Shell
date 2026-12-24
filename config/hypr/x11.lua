-- Keep X11 apps at the size of the screen in use: runs at login and whenever the screen
-- in use, its scale, or the layout changes. Loaded by hyprland.lua.
local waiting = false
local function update()
    if waiting then return end
    waiting = true
    hl.timer(function()
        waiting = false
        hl.exec_cmd("~/.config/hypr/scripts/x11-scale.sh")
    end, { timeout = 250, type = "oneshot" })
end
for _, event in ipairs({ "hyprland.start", "config.reloaded", "monitor.focused", "monitor.layout_changed", "monitor.removed" }) do
    hl.on(event, update)
end
