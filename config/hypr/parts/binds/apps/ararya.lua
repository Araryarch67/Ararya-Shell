-- The Ararya apps
local my = require("parts.common")
local mod = my.mod

hl.bind(mod .. " + I", my.shell("settings toggle"), { description = "Apps: Ararya Shell Settings" })
hl.bind(mod .. " + O", my.shell("arcade toggle"), { description = "Apps: Arcade: focus, stages, score" })
hl.bind(mod .. " + U", my.shell("updates toggle"), { description = "Apps: Ararya Updates" })
hl.bind("CTRL + SHIFT + Escape", my.shell("monitor toggle"), { description = "Apps: Ararya Monitor" })
hl.bind(mod .. " + H", my.shell("hub toggle"), { description = "Apps: Ararya Hub, all Ararya apps" })
hl.bind(mod .. " + SHIFT + F", my.shell("fonts toggle"), { description = "Apps: Ararya Fonts" })
hl.bind(mod .. " + slash", my.shell("assist toggle"), { description = "Apps: Ararya Assistant, finds what is wrong" })
hl.bind(mod .. " + C", my.shell("dev toggle"), { description = "Apps: Ararya Dev" })
hl.bind(mod .. " + G", my.shell("emulator toggle"), { description = "Apps: Ararya Emulator" })
hl.bind(mod .. " + SHIFT + U", my.shell("store toggle"), { description = "Apps: Ararya Store, find and install apps" })
hl.bind(mod .. " + SHIFT + G", my.shell("game toggle"), { description = "Apps: Ararya Game" })
