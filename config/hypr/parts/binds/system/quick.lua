-- Displays, themes and quick settings
local my = require("parts.common")
local mod = my.mod

hl.bind(mod .. " + P", my.shell("displays toggle"), { description = "System: Displays" })
hl.bind(mod .. " + K", my.shell("cheatsheet toggle"), { description = "System: Shortcut list" })
hl.bind(mod .. " + Z", my.shell("quick toggle"), { description = "System: Quick settings" })
hl.bind(mod .. " + N", my.shell("night toggle"), { description = "System: Night light" })
hl.bind(mod .. " + T", my.shell("theme toggle"), { description = "System: Themes" })
