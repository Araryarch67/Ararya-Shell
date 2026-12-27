local map = vim.keymap.set

map({ "n", "x", "o" }, "s", function() require("flash").jump() end, { desc = "Jump to letters" })
map({ "n", "x", "o" }, "S", function() require("flash").treesitter() end, { desc = "Jump select block" })
