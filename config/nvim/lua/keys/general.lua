-- Saving, lines, windows and files
local map = vim.keymap.set

-- wrapped lines count as lines, unless you say how many
map({ "n", "x" }, "j", "v:count == 0 ? 'gj' : 'j'", { expr = true, silent = true })
map({ "n", "x" }, "k", "v:count == 0 ? 'gk' : 'k'", { expr = true, silent = true })
map("n", "n", "'Nn'[v:searchforward] .. 'zv'", { expr = true, desc = "General next match" })
map("n", "N", "'nN'[v:searchforward] .. 'zv'", { expr = true, desc = "General previous match" })
map("x", "p", "P", { desc = "General paste and keep what was copied" })

map("n", ";", ":", { desc = "General command mode" })
map("i", "jk", "<ESC>", { desc = "General leave insert mode" })
map({ "i", "x" }, "<C-s>", "<cmd>w<CR><ESC>", { desc = "General save file" })
map("x", "<", "<gv", { desc = "General indent left" })
map("x", ">", ">gv", { desc = "General indent right" })
map("n", "<A-j>", "<cmd>m .+1<CR>==", { desc = "Lines move down" })
map("n", "<A-k>", "<cmd>m .-2<CR>==", { desc = "Lines move up" })
map("x", "<A-j>", ":m '>+1<CR>gv=gv", { desc = "Lines move down", silent = true })
map("x", "<A-k>", ":m '<-2<CR>gv=gv", { desc = "Lines move up", silent = true })

---------------------------------------------------------------- windows and files
for key, cmd in pairs { Up = "resize +2", Down = "resize -2", Left = "vertical resize -4", Right = "vertical resize +4" } do
  map("n", "<C-" .. key .. ">", "<cmd>" .. cmd .. "<CR>", { desc = "Window resize" })
end
map("n", "<leader>X", function()
  local here = vim.api.nvim_get_current_buf()
  for _, buf in ipairs(vim.fn.getbufinfo { buflisted = 1 }) do
    if buf.bufnr ~= here and buf.changed == 0 then
      require("nvchad.tabufline").close_buffer(buf.bufnr)
    end
  end
end, { desc = "Buffer close all others" })
map("n", "<leader>uu", function()
  vim.cmd "packadd nvim.undotree"
  vim.cmd "Undotree"
end, { desc = "General undo history" })
