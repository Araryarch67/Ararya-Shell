-- The keyboard layout chosen when Arch was installed (localectl), so nobody starts with a wrong one.
-- Ararya Shell Settings > Hyprland > Input wins over it. Loaded by hyprland.lua.
local M = { layout = "us", variant = "", model = "", options = "" }

local function read(path)
    local f = io.open(path)
    if not f then return "" end
    local t = f:read("a"); f:close()
    return t or ""
end
local x11, console = read("/etc/X11/xorg.conf.d/00-keyboard.conf"), read("/etc/vconsole.conf")
for key, name in pairs({ layout = "Layout", variant = "Variant", model = "Model", options = "Options" }) do
    local v = x11:match('\n%s*Option%s+"Xkb' .. name .. '"%s+"([^"]*)"') or console:match("\nXKB" .. name:upper() .. '="?([%w,_:%-()]*)') or ""
    if v ~= "" then M[key] = v end
end
-- only the console was set up, with names such as de-latin1
if x11 == "" and not console:find("XKBLAYOUT") then
    local map = ("\n" .. console):match('\nKEYMAP="?([%w%-_]+)') or ""
    local known = { de = "de", fr = "fr", es = "es", it = "it", pl = "pl", pt = "pt", br = "br", be = "be", dk = "dk", no = "no", fi = "fi", cz = "cz", hu = "hu", ru = "ru", tr = "tr", trq = "tr", trf = "tr",
        ua = "ua", gr = "gr", il = "il", ro = "ro", hr = "hr", slovene = "si", sk = "sk", nl = "nl", uk = "gb", sv = "se", la = "latam", jp106 = "jp", et = "ee", lt = "lt", lv = "lv", is = "is", cf = "ca", dvorak = "us", colemak = "us" }
    local name = map:match("^(%w+)")
    if name and known[name] then
        M.layout = known[name]
        if name == "dvorak" or name == "colemak" then M.variant = name end
        if name == "trf" then M.variant = "f" end
    end
    if map:match("^fr_CH") or map:match("^de_CH") then M.layout = "ch"; M.variant = map:match("^fr") and "fr" or "" end
end

-- Keyboards whose number row types symbols without Shift: the shortcuts then listen to the place of the key
local chosen = package.loaded["gui"] and type(package.loaded["gui"]) == "table" and package.loaded["gui"].config or {}
local first = tostring(chosen["input.kb_layout"] or M.layout):match("^%s*(%w+)") or "us"
local symbols = { fr = true, be = true, cz = true, sk = true, hu = false, lt = true, ma = true, dz = true }
function M.digit(i) if symbols[first] then return "code:" .. (i == 0 and 19 or 9 + i) end return i end
return M
