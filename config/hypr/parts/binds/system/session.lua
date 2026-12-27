-- Log out, lock and the power button
local my = require("parts.common")
local mod = my.mod

hl.bind(mod .. " + M", hl.dsp.exec_cmd("qs ipc call session toggle || hyprctl dispatch 'hl.dsp.exit()'"), { description = "System: Log out, restart or shut down" })
hl.bind("XF86PowerOff", my.shell("session toggle"), { description = "System: Power button" })   -- the shell keeps it from switching off at once
hl.bind(mod .. " + X", my.shell("session toggle"), { description = "System: Session menu" })
hl.bind(mod .. " + L", hl.dsp.exec_cmd("pidof -q hypridle && loginctl lock-session || ~/.config/hypr/scripts/lock.sh"), { description = "System: Lock screen" })
