-- One by one with the wheel, and all at once
local my = require("parts.common")
local mod = my.mod

hl.bind(mod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }), { description = "Workspaces: Cycle workspaces" })
hl.bind(mod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }), { description = "Workspaces: Cycle workspaces" })
hl.bind(mod .. " + Tab", my.shell("overview toggle"), { description = "Workspaces: Overview" })
