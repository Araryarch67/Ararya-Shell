-- Hyprland blames a mistake on the line that called it. gui.lua and shortcuts.lua stand in between, so without this
-- every mistake would seem to be theirs. where(call, ...) does the call in the name of the line you wrote.
local between = { ["gui.lua"] = true, ["shortcuts.lua"] = true, ["where.lua"] = true }

return function(call, ...)
    local level, at = 2, debug.getinfo(2, "Sl")
    while at and (at.currentline < 1 or between[at.source:match("[^/]*$")]) do
        level = level + 1
        at = debug.getinfo(level, "Sl")
    end
    -- a function that has only this call, on the same line of a file with the same name
    local same = at and load(("\n"):rep(at.currentline - 1) .. "local call = ... return function(...) return call(...) end", at.source, "t")
    if not same then return call(...) end
    return same(call)(...)
end
