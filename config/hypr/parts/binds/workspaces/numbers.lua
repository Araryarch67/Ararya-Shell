-- Workspaces by number: go there, or send the window there with SHIFT or ALT
local mod = require("parts.common").mod
local kb = require("keyboard")

for i = 1, 10 do
    local key = kb.digit(i % 10) -- 10 maps to key 0
    hl.bind(mod .. " + " .. key,             hl.dsp.focus({ workspace = i}), { description = "Workspaces: Go to workspace" })
    hl.bind(mod .. " + SHIFT + " .. key,     hl.dsp.window.move({ workspace = i }), { description = "Workspaces: Send window to workspace" })
    hl.bind(mod .. " + ALT + " .. key,       hl.dsp.window.move({ workspace = i }), { description = "Workspaces: Send window to workspace" })
end
