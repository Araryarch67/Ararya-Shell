local map = vim.keymap.set

map("n", "<leader>rr", function() require("utils.scripts").pick() end, { desc = "Run project script" })
map("n", "<leader>gv", "<cmd>DiffviewOpen<CR>", { desc = "Git view all changes" })
map("n", "<leader>gh", "<cmd>DiffviewFileHistory %<CR>", { desc = "Git history of file" })
map("n", "<leader>gq", "<cmd>DiffviewClose<CR>", { desc = "Git close view" })
map("n", "<leader>wp", "<cmd>LivePreview start<CR>", { desc = "Web live preview" })
map("n", "<leader>wP", "<cmd>LivePreview close<CR>", { desc = "Web stop preview" })
map("n", "<leader>wr", function() require("utils.http").run() end, { desc = "Web send request" })
map("n", "<leader>wc", function() require("utils.http").copy() end, { desc = "Web copy request as curl" })
map("n", "<leader>rf", function() require("utils.scripts").file() end, { desc = "Run this file" })
map("n", "<leader>rl", function() require("utils.scripts").again() end, { desc = "Run last one again" })
