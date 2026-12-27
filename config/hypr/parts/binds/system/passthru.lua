-- Send every key to the app, for virtual machines and remote desktops. The same keys bring the shortcuts back
local mod = require("parts.common").mod

hl.bind(mod .. " + SHIFT + Escape", function()
    hl.dispatch(hl.dsp.submap("passthru"))
    hl.exec_cmd("notify-send -a 'Ararya Shell' 'All keys go to the app' 'Super + Shift + Esc brings your shortcuts back'")
end, { description = "System: Send all keys to the app" })

hl.define_submap("passthru", function()
    hl.bind(mod .. " + SHIFT + Escape", function()
        hl.dispatch(hl.dsp.submap("reset"))
        hl.exec_cmd("notify-send -a 'Ararya Shell' 'Your shortcuts are back'")
    end, { description = "System: Send all keys to the app" })
end)
