-- Lets Ararya Shell Settings change shortcuts without editing the files in parts/binds/.
-- shortcuts-data.lua maps the original keys to new ones; false turns a shortcut off.
local where = require("where")
local ok, custom = pcall(require, "shortcuts-data")
if not ok or type(custom) ~= "table" then custom = {} end

local order = { SUPER = 1, CTRL = 2, ALT = 3, SHIFT = 4 }
local function canon(keys)
    local mods, key = {}, ""
    for part in tostring(keys):gmatch("[^+]+") do
        local word = part:match("^%s*(.-)%s*$"):upper()
        local place = word:match("^CODE:1(%d)$")      -- the number row, see keyboard.lua
        if place then word = tostring((tonumber(place) + 1) % 10) end
        if order[word] then mods[#mods + 1] = word elseif word ~= "" then key = word end
    end
    table.sort(mods, function(a, b) return order[a] < order[b] end)
    mods[#mods + 1] = key
    return table.concat(mods, " + ")
end

local bind = hl.bind
hl.bind = function(keys, action, opts)
    local new = custom[canon(keys)]
    if new == nil then return where(bind, keys, action, opts) end
    -- a number chosen in the settings, on a keyboard that needs Shift for it
    local kb = package.loaded["keyboard"]
    if new and type(kb) == "table" then new = new:gsub("%f[%w](%d)$", function(d) return tostring(kb.digit(tonumber(d))) end) end
    local b = where(bind, new or keys, action, opts)
    if new == false then b:set_enabled(false) end
    return b
end
