-- The scratchpad
local mod = require("parts.common").mod

hl.bind(mod .. " + S",         hl.dsp.workspace.toggle_special("magic"), { description = "Workspaces: Toggle scratchpad" })
hl.bind(mod .. " + ALT + S",   hl.dsp.window.move({ workspace = "special:magic" }), { description = "Workspaces: Send window to scratchpad" })
