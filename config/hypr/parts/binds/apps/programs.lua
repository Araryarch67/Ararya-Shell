-- Your own programs, chosen in Settings > Default apps
local my = require("parts.common")
local mod = my.mod

hl.bind(mod .. " + E", hl.dsp.exec_cmd(my.files), { description = "Apps: File manager" })
hl.bind(mod .. " + Return", hl.dsp.exec_cmd(my.terminal), { description = "Apps: Terminal" })
hl.bind(mod .. " + B", hl.dsp.exec_cmd(my.browser), { description = "Apps: Browser" })
