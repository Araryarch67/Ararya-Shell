local map = vim.keymap.set

local function test(fn)
  return function() fn(require "neotest") end
end
map("n", "<leader>tr", test(function(t) t.run.run() end), { desc = "Test run nearest" })
map("n", "<leader>tf", test(function(t) t.run.run(vim.fn.expand "%") end), { desc = "Test run file" })
map("n", "<leader>td", test(function(t) t.run.run { strategy = "dap" } end), { desc = "Test debug nearest" })
map("n", "<leader>ts", test(function(t) t.summary.toggle() end), { desc = "Test summary" })
map("n", "<leader>to", test(function(t) t.output.open { enter = true } end), { desc = "Test output" })
