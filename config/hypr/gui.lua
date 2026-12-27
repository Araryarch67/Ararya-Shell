-- Lets Ararya Shell Settings > Hyprland change everything without editing the files in parts/.
-- Loaded at the very top of hyprland.lua; the last line there calls finish().
--   gui-data.lua   what was changed in Settings, written by the shell
--   ararya-gui.json (runtime folder)   what the config itself declares, read by the shell
-- Safe to delete: hyprland.lua then works on its own again.
local M = {}
local where = require("where")
local ok, data = pcall(require, "gui-data") -- may be missing; a mistake in it is reported
if not ok or type(data) ~= "table" then data = {} end
local edits, added = data.edits or {}, data.added or {}
M.config = data.config or {}
local seen, problems, done = {}, {}, false

local function text(s) return '"' .. s:gsub('[%c"\\]', function(c) return ("\\u%04x"):format(c:byte()) end) .. '"' end
local function json(v)
    local t = type(v)
    if t == "string" then return text(v)
    elseif t == "boolean" then return tostring(v)
    elseif t == "number" then return math.type(v) == "integer" and tostring(v) or ("%.10g"):format(v)
    elseif t ~= "table" then return text("<" .. t .. ">") end
    local out = {}
    if #v > 0 then
        for i = 1, #v do out[i] = json(v[i]) end
        return "[" .. table.concat(out, ",") .. "]"
    end
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = tostring(k) end
    table.sort(keys)
    for i, k in ipairs(keys) do out[i] = text(k) .. ":" .. json(v[k]) end
    return "{" .. table.concat(out, ",") .. "}"
end
M.json = json

local function copy(t)
    local c = {}
    for k, v in pairs(t) do c[k] = v end
    return c
end

-- remember what the config declares; returns the edit made in Settings, if any
local count = {}
local function note(kind, id, spec)
    local key = kind .. "\0" .. id
    count[key] = (count[key] or 0) + 1
    if count[key] > 1 then id = id .. "#" .. count[key] end
    seen[kind] = seen[kind] or {}
    table.insert(seen[kind], { id = id, spec = spec })
    return edits[kind] and edits[kind][id]
end

local real = {}
local function wrap(kind, name, switchable)
    local call = hl[name]
    real[kind] = call
    hl[name] = function(spec, ...)
        if done or type(spec) ~= "table" then return where(call, spec, ...) end
        local e = note(kind, json(spec), spec)
        if e == nil then return where(call, spec, ...) end
        if e == false then
            if not switchable then return end
            local off = copy(spec)
            off.enabled = false
            return where(call, off, ...)
        end
        for k, v in pairs(e) do -- Lua functions cannot be edited, keep the original
            if v == "<function>" then e[k] = spec[k] end
        end
        return where(call, e, ...)
    end
end
wrap("window_rules", "window_rule", true)
wrap("layer_rules", "layer_rule", true)
wrap("workspace_rules", "workspace_rule", true)
wrap("gestures", "gesture")
wrap("devices", "device")
wrap("permissions", "permission")

local env = hl.env
hl.env = function(name, value, ...)
    if done then return where(env, name, value, ...) end
    local e = note("env", tostring(name), { name = name, value = tostring(value) })
    if e == false then return end
    if e then return where(env, e.name, e.value, ...) end
    return where(env, name, value, ...)
end

local curve = hl.curve
hl.curve = function(name, spec, ...)
    if done or type(spec) ~= "table" then return where(curve, name, spec, ...) end
    local e = note("curves", tostring(name), spec)
    return where(curve, name, e or spec, ...)
end

-- commands inside hl.on("hyprland.start", ...) can be changed or turned off one by one
local on = hl.on
local when = { ["hyprland.start"] = "start", ["hyprland.shutdown"] = "shutdown" }
local function listed(fn, at)
    local info = debug.getinfo(fn, "S")
    local file = info and info.source:sub(1, 1) == "@" and io.open(info.source:sub(2))
    if not file then return end
    local n = 0
    for line in file:lines() do
        n = n + 1
        if n > info.lastlinedefined then break end
        if n >= info.linedefined and not line:match("^%s*%-%-") then
            for lit in line:gmatch("hl%.exec_cmd(%b())") do
                local f = load("return " .. lit, "cmd", "t", {})
                local good, cmd = pcall(f or error)
                if good and type(cmd) == "string" then note("autostart", at .. " " .. cmd, { cmd = cmd, when = at }) end
            end
        end
    end
    file:close()
end
hl.on = function(event, fn, ...)
    local at = when[event]
    if done or not at or type(fn) ~= "function" then return on(event, fn, ...) end
    pcall(listed, fn, at)
    return on(event, function(...)
        local exec = hl.exec_cmd
        hl.exec_cmd = function(cmd, ...)
            local e = edits.autostart and edits.autostart[at .. " " .. tostring(cmd)]
            if e == false then return end
            return exec(e and e.cmd or cmd, ...)
        end
        local good, err = pcall(fn, ...)
        hl.exec_cmd = exec
        if not good then error(err, 0) end
    end, ...)
end

local function try(kind, name, fn, ...)
    local good, err = pcall(fn, ...)
    if not good then problems[#problems + 1] = { kind = kind, name = tostring(name), message = tostring(err) } end
end

function M.finish()
    if done then return end
    done = true
    for key, value in pairs(data.config or {}) do try("config", key, hl.config, { [key] = value }) end
    for name, spec in pairs(data.curves or {}) do try("curves", name, curve, name, spec) end
    for leaf, a in pairs(data.animations or {}) do
        local s = copy(a)
        s.leaf = leaf
        try("animations", leaf, hl.animation, s)
    end
    for _, kind in ipairs({ "window_rules", "layer_rules", "workspace_rules", "gestures", "devices", "permissions" }) do
        for i, spec in ipairs(added[kind] or {}) do try(kind, i, real[kind], spec) end
    end
    for i, e in ipairs(added.env or {}) do try("env", i, env, e.name, e.value) end
    for i, b in ipairs(added.binds or {}) do
        try("binds", i, function()
            local action
            if b.command then action = hl.dsp.exec_cmd(b.command)
            else action = assert(load("return " .. b.action, b.action))() end
            assert(hl.bind(b.keys, action, b.flags or {}), "The keys or the action are not valid")
        end)
    end
    for _, a in ipairs(added.autostart or {}) do
        if a.when == "reload" then hl.exec_cmd(a.cmd)
        else on(a.when == "shutdown" and "hyprland.shutdown" or "hyprland.start", function() hl.exec_cmd(a.cmd) end) end
    end
    local dir, sig = os.getenv("XDG_RUNTIME_DIR"), os.getenv("HYPRLAND_INSTANCE_SIGNATURE")
    local file = dir and sig and io.open(dir .. "/hypr/" .. sig .. "/ararya-gui.json", "w")
    if file then
        file:write('{"seen":' .. json(seen) .. ',"problems":' .. (#problems > 0 and json(problems) or '[]') .. '}')
        file:close()
    end
end

return M
