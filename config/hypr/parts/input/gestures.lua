-- Gestures with three and four fingers
hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "workspace"
})
-- The rest of the touchpad gestures belong to the shell
for _, g in ipairs({ { 3, "up", "overview toggle" }, { 3, "down", "dashboard toggle" }, { 4, "up", "launcher toggle" }, { 4, "down", "quick toggle" } }) do
    hl.gesture({ fingers = g[1], direction = g[2], action = function() hl.exec_cmd("qs ipc call " .. g[3]) end })
end
-- 4 fingers left and right: the volume follows them
local slid = 0
hl.gesture({ fingers = 4, direction = "horizontal", action = {
    start = function() slid = 0 end,
    update = function(e)
        slid = slid + (e.delta and e.delta.x or 0)
        if math.abs(slid) >= 40 then hl.exec_cmd("qs ipc call sound step " .. (slid > 0 and 1 or -1)); slid = 0 end
    end,
} })
