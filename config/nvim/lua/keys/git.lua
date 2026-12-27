local map = vim.keymap.set

map("n", "<leader>gg", function()
  require("nvchad.term").toggle { pos = "float", id = "lazygit", cmd = "lazygit; exit" }
end, { desc = "Git open lazygit" })
map("n", "]c", function()
  if vim.wo.diff then vim.cmd.normal { "]c", bang = true } else require("gitsigns").nav_hunk "next" end
end, { desc = "Git next change" })
map("n", "[c", function()
  if vim.wo.diff then vim.cmd.normal { "[c", bang = true } else require("gitsigns").nav_hunk "prev" end
end, { desc = "Git previous change" })
map("n", "<leader>gp", "<cmd>Gitsigns preview_hunk<CR>", { desc = "Git preview change" })
map({ "n", "x" }, "<leader>gs", ":Gitsigns stage_hunk<CR>", { desc = "Git stage change or lines", silent = true })
map({ "n", "x" }, "<leader>gr", ":Gitsigns reset_hunk<CR>", { desc = "Git undo change or lines", silent = true })
map("n", "<leader>gS", "<cmd>Gitsigns stage_buffer<CR>", { desc = "Git stage file" })
map("n", "<leader>gB", "<cmd>Gitsigns blame<CR>", { desc = "Git blame file" })
map({ "o", "x" }, "ih", "<cmd>Gitsigns select_hunk<CR>", { desc = "a change of git" })
map("n", "<leader>gb", "<cmd>Gitsigns blame_line full=true<CR>", { desc = "Git blame line" })
map("n", "<leader>gd", "<cmd>Gitsigns diffthis<CR>", { desc = "Git diff file" })
