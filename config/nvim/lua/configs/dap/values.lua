-- While the program stands still, every variable of the function you are in shows its value at the end of the line.
local dap = require "dap"
local ns = vim.api.nvim_create_namespace "ararya_dap_values"

local function clear()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) then
      vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    end
  end
end

--- Writes the values next to the last place above `line` where each name stands
local function show(buf, line, values)
  local ok, parser = pcall(vim.treesitter.get_parser, buf, nil, { error = false })
  local first, words = math.max(0, line - 200), {}
  if ok and parser then
    -- not further up than the function
    local node = vim.treesitter.get_node { bufnr = buf, pos = { line, 0 }, ignore_injections = true }
    while node do
      if node:type():find "function" or node:type():find "method" then
        first = math.max(first, (node:range()))
        break
      end
      node = node:parent()
    end
  end
  for i, text in ipairs(vim.api.nvim_buf_get_lines(buf, first, line + 1, false)) do
    for name in text:gmatch "[%a_$][%w_]*" do
      if values[name] then
        words[name] = first + i - 1
      end
    end
  end
  local rows = {}
  for name, row in pairs(words) do
    rows[row] = rows[row] or {}
    table.insert(rows[row], name)
  end
  for row, names in pairs(rows) do
    table.sort(names)
    local text = {}
    for _, name in ipairs(names) do
      text[#text + 1] = { "  " .. name .. " = ", "NonText" }
      text[#text + 1] = { values[name], "DiagnosticVirtualTextInfo" }
    end
    vim.api.nvim_buf_set_extmark(buf, ns, row, 0, { virt_text = text, hl_mode = "combine" })
  end
end

dap.listeners.after.scopes.ararya_values = function(session, _, body)
  clear()
  local frame = session.current_frame
  local path = frame and frame.source and frame.source.path
  local buf = path and vim.fn.bufnr(path) or -1
  if buf == -1 or not body then
    return
  end
  local values, line = {}, frame.line - 1
  local wait = 0
  local scopes = vim.tbl_filter(function(s)
    return not s.expensive and not s.name:find "[Gg]lobal" and not s.name:find "[Rr]egister" and not s.name:find "[Ss]tatic"
  end, body.scopes or {})
  for _, s in ipairs(scopes) do
    wait = wait + 1
    session:request("variables", { variablesReference = s.variablesReference }, function(_, r)
      for _, v in ipairs(r and r.variables or {}) do
        local value = tostring(v.value):gsub("%s+", " ")
        values[v.name] = values[v.name] or (vim.fn.strchars(value) > 50 and vim.fn.strcharpart(value, 0, 49) .. "…" or value)
      end
      wait = wait - 1
      if wait == 0 and vim.api.nvim_buf_is_loaded(buf) and session.current_frame == frame then
        clear()
        show(buf, line, values)
      end
    end)
  end
end

for _, event in ipairs { "event_continued", "event_terminated", "event_exited", "disconnect" } do
  dap.listeners.before[event].ararya_values = clear
end
