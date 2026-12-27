-- Go to the window next to this one
local mod = require("parts.common").mod

hl.bind(mod .. " + left",  hl.dsp.focus({ direction = "left" }), { description = "Windows: Move focus" })
hl.bind(mod .. " + right", hl.dsp.focus({ direction = "right" }), { description = "Windows: Move focus" })
hl.bind(mod .. " + up",    hl.dsp.focus({ direction = "up" }), { description = "Windows: Move focus" })
hl.bind(mod .. " + down",  hl.dsp.focus({ direction = "down" }), { description = "Windows: Move focus" })
