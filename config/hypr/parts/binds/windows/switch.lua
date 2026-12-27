-- Alt + Tab: the next window on this workspace, left to right, brought to the front
local function cycle(step)
    return function()
        local now = hl.get_active_window()
        local ws = now and now.workspace or hl.get_active_workspace()
        if not ws then return end
        local list = {}
        for _, w in ipairs(hl.get_workspace_windows(ws)) do if w.mapped and not w.hidden then list[#list + 1] = w end end
        if #list == 0 then return end
        table.sort(list, function(a, b)
            if a.at.x ~= b.at.x then return a.at.x < b.at.x end
            if a.at.y ~= b.at.y then return a.at.y < b.at.y end
            return a.address < b.address
        end)
        local at = step > 0 and 0 or 1
        for i, w in ipairs(list) do if now and w.address == now.address then at = i end end
        local to = list[(at - 1 + step) % #list + 1]
        hl.dispatch(hl.dsp.focus({ window = "address:" .. to.address }))
        hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top" }))
        if #list > 1 then hl.exec_cmd("qs ipc call switcher flash") end
    end
end

hl.bind("ALT + Tab",         cycle(1), { repeating = true, description = "Windows: Next window" })
hl.bind("ALT + SHIFT + Tab", cycle(-1), { repeating = true, description = "Windows: Previous window" })
