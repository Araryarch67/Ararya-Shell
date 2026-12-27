-- Move a window: it changes places with its neighbour; a floating one moves a bit
local mod = require("parts.common").mod

for key, way in pairs({ left = { -60, 0 }, right = { 60, 0 }, up = { 0, -60 }, down = { 0, 60 } }) do
    hl.bind(mod .. " + SHIFT + " .. key, function()
        local w = hl.get_active_window()
        if not w then return end
        if w.floating then hl.dispatch(hl.dsp.window.move({ x = way[1], y = way[2], relative = true }))
        else hl.dispatch(hl.dsp.window.swap({ direction = key })) end
    end, { repeating = true, description = "Windows: Swap window with its neighbour" })
end
