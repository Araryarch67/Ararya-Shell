-- Pictures and films of the screen
local my = require("parts.common")
local mod = my.mod

hl.bind("Print", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot-area.sh full"), { description = "System: Screenshot full screen" })
hl.bind(mod .. " + SHIFT + S", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot-area.sh"), { description = "System: Screenshot area" })
hl.bind(mod .. " + Print", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot-area.sh salin"), { description = "System: Screenshot area to clipboard" })
hl.bind(mod .. " + SHIFT + R", my.shell("screenshot record"), { description = "System: Record the screen, or stop" })
hl.bind(mod .. " + SHIFT + D", my.shell("screenshot draw"), { description = "System: Screenshot and draw on it" })
hl.bind(mod .. " + SHIFT + T", my.shell("screenshot text"), { description = "System: Copy text from the screen" })
hl.bind(mod .. " + SHIFT + C", my.shell("screenshot color"), { description = "System: Pick a color" })
