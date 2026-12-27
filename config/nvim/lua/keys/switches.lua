local map = vim.keymap.set

map("n", "<leader>qs", function() require("persistence").load() end, { desc = "Session restore this folder" })
map("n", "<leader>ql", function() require("persistence").load { last = true } end, { desc = "Session restore last" })
map("n", "<leader>uf", function()
  vim.g.disable_autoformat = not vim.g.disable_autoformat
  vim.notify("Format on save: " .. (vim.g.disable_autoformat and "off" or "on"))
end, { desc = "Toggle format on save" })
map("n", "<leader>uh", function()
  vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled())
end, { desc = "Toggle type hints" })
map("n", "<leader>uw", "<cmd>set wrap!<CR>", { desc = "Toggle line wrap" })
map("n", "<leader>us", "<cmd>set spell!<CR>", { desc = "Toggle spelling" })
map("n", "<leader>ub", "<cmd>Gitsigns toggle_current_line_blame<CR>", { desc = "Toggle blame in the line" })
map("n", "<leader>ud", function()
  vim.diagnostic.enable(not vim.diagnostic.is_enabled())
end, { desc = "Toggle errors and warnings" })
