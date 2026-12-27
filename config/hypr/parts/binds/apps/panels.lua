-- Panels of the shell
local my = require("parts.common")
local mod = my.mod

-- Super alone; "release" keeps it quiet when Super is part of another shortcut
hl.bind(mod .. " + Super_L", hl.dsp.exec_cmd(my.menu), { release = true, description = "Apps: Launcher" })

hl.bind(mod .. " + W", my.shell("wallpaper toggle"), { description = "Apps: Choose wallpaper" })
hl.bind(mod .. " + D", my.shell("dashboard toggle"), { description = "Apps: Dashboard" })
hl.bind(mod .. " + V", my.shell("clipboard toggle"), { description = "Apps: Clipboard history" })
hl.bind(mod .. " + period", my.shell("launcher emoji"), { description = "Apps: Emoji" })
hl.bind(mod .. " + SHIFT + A", my.shell("notifs toggle"), { description = "Apps: Notification center" })
