-- Loads a list of files. A mistake in one is reported by Hyprland and stops only that one;
-- a file that is not there is remembered here, so the others still load, and report() names it at the end.
local M = {}
local missing = {}
local here = debug.getinfo(1, "S").source:match("^@(.*/)") or ""

function M.all(folder, names)
    for _, name in ipairs(names) do
        local part = folder .. "." .. name
        if package.searchpath(part, package.path) then require(part)
        else missing[#missing + 1] = here .. part:gsub("%.", "/") .. ".lua:1: this file is missing" end
    end
end

function M.report()
    if #missing > 0 then error(table.concat(missing, "\n"), 0) end
end

return M
