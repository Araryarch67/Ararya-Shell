local map = vim.keymap.set

map("n", "<leader>ld", "<cmd>Trouble diagnostics toggle<CR>", { desc = "List problems in project" })
map("n", "<leader>lb", "<cmd>Trouble diagnostics toggle filter.buf=0<CR>", { desc = "List problems in file" })
map("n", "<leader>ls", "<cmd>Trouble symbols toggle<CR>", { desc = "List file outline" })
