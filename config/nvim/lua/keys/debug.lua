local map = vim.keymap.set

local function dap(name, ...)
  local args = { ... }
  return function() require("dap")[name](unpack(args)) end
end
map("n", "<leader>db", dap "toggle_breakpoint", { desc = "Debug toggle breakpoint" })
map("n", "<leader>dB", function()
  vim.ui.input({ prompt = "Condition: " }, function(c)
    if c and c ~= "" then require("dap").set_breakpoint(c) end
  end)
end, { desc = "Debug conditional breakpoint" })
map("n", "<leader>dc", dap "continue", { desc = "Debug start / continue" })
map("n", "<leader>do", dap "step_over", { desc = "Debug step over" })
map("n", "<leader>di", dap "step_into", { desc = "Debug step into" })
map("n", "<leader>dO", dap "step_out", { desc = "Debug step out" })
map("n", "<leader>dt", dap "terminate", { desc = "Debug stop" })
map("n", "<leader>du", function() require("dapui").toggle() end, { desc = "Debug toggle panel" })
map("n", "<leader>dl", dap "run_last", { desc = "Debug last one again" })
map("n", "<leader>dC", dap "run_to_cursor", { desc = "Debug run to cursor" })
map("n", "<leader>dp", dap "pause", { desc = "Debug pause" })
map("n", "<leader>dx", dap "clear_breakpoints", { desc = "Debug remove all breakpoints" })
map("n", "<leader>dL", function()
  vim.ui.input({ prompt = "Write to the log ({name} for a value): " }, function(m)
    if m and m ~= "" then require("dap").set_breakpoint(nil, nil, m) end
  end)
end, { desc = "Debug log a line, without stopping" })
map({ "n", "x" }, "<leader>de", function() require("dapui").eval(nil, { enter = true }) end, { desc = "Debug look into value" })

-- the keys other editors use
map("n", "<F5>", dap "continue", { desc = "Debug start / continue" })
map("n", "<F9>", dap "toggle_breakpoint", { desc = "Debug toggle breakpoint" })
map("n", "<F10>", dap "step_over", { desc = "Debug step over" })
map("n", "<F11>", dap "step_into", { desc = "Debug step into" })
map("n", "<F12>", dap "step_out", { desc = "Debug step out" })
