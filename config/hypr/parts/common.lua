-- What the other parts share: the main key, your programs, and how to call the shell.
-- Ararya Shell Settings > Default apps writes apps-data.lua, which wins over the names here.
local found, apps = pcall(require, "apps-data")
if not found or type(apps) ~= "table" then apps = {} end

return {
    mod      = "SUPER", -- the "Windows" key
    terminal = apps.terminal or "kitty",
    files    = apps.files or "dolphin",
    browser  = apps.browser or "firefox",
    menu     = "qs ipc call launcher toggle || wofi --show drun --allow-images",

    -- shell("dashboard toggle") is an action for hl.bind
    shell = function(call) return hl.dsp.exec_cmd("qs ipc call " .. call) end,
}
