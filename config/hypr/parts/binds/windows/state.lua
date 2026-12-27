-- Close, float, full screen
local mod = require("parts.common").mod

hl.bind(mod .. " + Q", hl.dsp.window.close(), { description = "Windows: Close window" })
hl.bind(mod .. " + F", hl.dsp.window.float({ action = "toggle" }), { description = "Windows: Toggle floating" })
hl.bind(mod .. " + A", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }), { description = "Windows: Toggle full screen" })
hl.bind(mod .. " + SHIFT + P", hl.dsp.window.pseudo(), { description = "Windows: Toggle pseudo" })
hl.bind(mod .. " + J", hl.dsp.layout("togglesplit"), { description = "Windows: Toggle split" })    -- dwindle only
