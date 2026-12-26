-- Display modes for Ararya Shell (SUPER + P). Settings live in displays-data.lua, written by the shell.
-- Loaded by hyprland.lua; safe to delete, Hyprland then falls back to its normal monitor rules.
-- "external" only turns the laptop screen off while another monitor is really connected,
-- and turns it back on as soon as that monitor goes away.
local ok, data = pcall(require, "displays-data")
if not ok or type(data) ~= "table" then data = {} end
local saved, modes, places = data.monitors or {}, data.modes or {}, data.places or {}
local spot = {} -- where the screens of this set belong
local several = false -- a screen is only switched off by itself while there are others

local function internal(name)
    if data.internal then return name == data.internal end
    return name:match("^eDP") or name:match("^LVDS") or name:match("^DSI")
end
local function placeholder(name) return name == "" or name:match("^FALLBACK") end

local function rule(name, desc, extra)
    local s = saved[desc] or {}
    if s.off and several and not (extra and extra.disabled == false) then return hl.monitor({ output = name, disabled = true }) end
    local r = {
        output = name, mode = s.mode or "preferred", position = spot[desc] or s.position or (extra and extra.at) or "auto",
        scale = s.scale or (extra and extra.zoom) or 1, transform = s.transform or 0,
    }
    for k, v in pairs(s) do if r[k] == nil and k ~= "off" then r[k] = v end end -- color, HDR, refresh rate, reserved space
    for k, v in pairs(extra or {}) do if k ~= "at" and k ~= "zoom" then r[k] = v end end
    hl.monitor(r)
end

-- a closed laptop with a screen connected uses only that screen
local shut = false
do
    local p = io.popen("cat /proc/acpi/button/lid/*/state 2>/dev/null")
    if p then shut = (p:read("a") or ""):find("closed") ~= nil; p:close() end
end

local last
local function apply(first)
    local panel, others, dark, found, zoom = data.internal or "eDP-1", {}, false, false, "auto"
    local many = {}
    for _, m in ipairs(hl.get_monitors({ all = true }) or hl.get_monitors() or {}) do
        if internal(m.name) then panel = m.name; found = true; dark = m.enabled == false
        elseif not placeholder(m.name) then others[#others + 1] = { name = m.name, desc = (m.description or "") ~= "" and m.description or m.name, tall = m.height or 0 } end
    end
    -- a desktop computer: the first monitor takes the place of the laptop screen, so "only this one" never leaves you in the dark
    if not found and others[1] then
        table.sort(others, function(a, b) return a.name < b.name end)
        local main = table.remove(others, 1)
        many[main.desc] = 1
        panel, zoom = main.name, main.tall >= 2160 and 1.5 or 1     -- TVs report made-up sizes, so "auto" would zoom in
    end
    -- two of the same kind without a serial number: only their plug tells them apart
    for _, o in ipairs(others) do many[o.desc] = (many[o.desc] or 0) + 1 end
    for _, o in ipairs(others) do if many[o.desc] > 1 then o.desc = o.name end end
    local set = {}
    for i, o in ipairs(others) do set[i] = o.desc end
    table.sort(set)
    local together = table.concat(set, "|")
    spot = places[together] or {}
    several = #others > 1
    table.sort(others, function(a, b) return a.name < b.name end)
    -- every set of monitors remembers its own mode, a new set starts like its first monitor did
    local mode = others[1] and (modes[together] or modes[others[1].desc]) or "extend"
    if shut and found and #others > 0 then mode = "external" end
    local key = mode
    for _, o in ipairs(others) do key = key .. "|" .. o.name end
    -- all of the others switched off one by one: never leave you in the dark
    local lit = 0
    for _, o in ipairs(others) do if not (several and saved[o.desc] and saved[o.desc].off) then lit = lit + 1 end end
    if mode == "external" and lit == 0 then mode = "extend" end
    if not first and key == last then return end
    last = key

    -- rule for monitors that have no rule of their own yet
    -- native resolution, one pixel per pixel: sharp and not zoomed in
    hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

    for _, o in ipairs(others) do
        if mode == "internal" then hl.monitor({ output = o.name, disabled = true })
        elseif mode == "mirror" then rule(o.name, o.desc, { mirror = panel })
        else rule(o.name, o.desc) end
    end
    if mode == "external" and #others > 0 then hl.monitor({ output = panel, disabled = true })
    else
        rule(panel, panel, { disabled = false, at = "0x0", zoom = zoom })
        -- a screen that is already off only comes back with a reload
        if dark and not first then hl.exec_cmd("hyprctl reload") end
    end
end

apply(true)
-- the event can arrive before the list is up to date, so look again a moment later
local function check()
    apply()
    hl.timer(function() apply() end, { timeout = 150, type = "oneshot" })
    hl.timer(function() apply() end, { timeout = 800, type = "oneshot" })
end
hl.bind("switch:on:Lid Switch", function() shut = true; apply() end, { locked = true, description = "Laptop closed" })
hl.bind("switch:off:Lid Switch", function() shut = false; apply() end, { locked = true, description = "Laptop opened" })
hl.on("monitor.added", check)
hl.on("monitor.removed", check)
