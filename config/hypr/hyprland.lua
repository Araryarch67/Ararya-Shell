-- Ararya Shell on Hyprland: this file only says what is loaded, in which order. The settings are in parts/.
--
--   Your own changes   custom.lua, next to this file. Updates never touch it. Settings also has most of it with buttons.
--   Something wrong?   hyprctl configerrors names the file and the line. A mistake stops only the file it is in.
--   Find the culprit   put -- before a line below, or in the init.lua of a folder, and save; Hyprland loads again by itself.
--
-- https://wiki.hypr.land/configuring/

-- The shell shows mistakes in this config (modules/dialogs/ConfigErrors.qml). When it does not run, Hyprland does it.
do
    local p = io.popen("pgrep -u $(id -u) -x 'qs|quickshell|[.]quickshell-wra'")
    local on = p and p:read("l")
    if p then p:close() end
    hl.config({ debug = { suppress_errors = on ~= nil } })
end

-- What Ararya Shell Settings changes. These two watch the calls below, so they come first
pcall(require, "gui")
pcall(require, "shortcuts")

-- Each of these is a file or a folder in parts/. The init.lua of a folder lists what is in it
local load = require("load")
load.all("parts", {
    "screens",    -- monitors
    "env",        -- environment variables
    "look",       -- gaps, borders, corners, shadow, blur, layout
    "animations", -- how things move
    "system",     -- X11, HDR, waking up
    "input",      -- keyboard, mouse, touchpad, gestures
    "rules",      -- windows and panels that behave differently
    "autostart",  -- what starts with Hyprland
    "binds",      -- shortcuts
})

-- These may be missing, so pcall. A mistake in them is still reported
pcall(require, "colors") -- written by matugen from your wallpaper
pcall(require, "custom") -- yours

-- What was chosen in Settings > Hyprland wins over everything above, so this comes after them
pcall(function() require("gui").finish() end)

load.report() -- files that are missing; stops here, so this is the last line
