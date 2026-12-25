require "nvchad.mappings"

-- The first word of desc is the group in the cheatsheet (<leader>ch)
local map = vim.keymap.set

map("n", ";", ":", { desc = "General command mode" })
map("i", "jk", "<ESC>", { desc = "General leave insert mode" })
map({ "i", "x" }, "<C-s>", "<cmd>w<CR><ESC>", { desc = "General save file" })
map("x", "<", "<gv", { desc = "General indent left" })
map("x", ">", ">gv", { desc = "General indent right" })
map("n", "<A-j>", "<cmd>m .+1<CR>==", { desc = "Lines move down" })
map("n", "<A-k>", "<cmd>m .-2<CR>==", { desc = "Lines move up" })
map("x", "<A-j>", ":m '>+1<CR>gv=gv", { desc = "Lines move down", silent = true })
map("x", "<A-k>", ":m '<-2<CR>gv=gv", { desc = "Lines move up", silent = true })

---------------------------------------------------------------- code
local function action(kind)
  return function()
    vim.lsp.buf.code_action { apply = true, context = { only = { kind }, diagnostics = {} } }
  end
end
map({ "n", "x" }, "<leader>ca", vim.lsp.buf.code_action, { desc = "Code actions" })
map("n", "<leader>co", action "source.organizeImports", { desc = "Code organize imports" })
map("n", "<leader>ce", function()
  if vim.fn.exists ":LspEslintFixAll" == 2 then
    vim.cmd "LspEslintFixAll"
  else
    vim.notify "ESLint is not active in this file"
  end
end, { desc = "Code ESLint fix all" })
map("n", "<leader>cd", vim.diagnostic.open_float, { desc = "Code show error detail" })
map("n", "<leader>fr", "<cmd>Telescope lsp_references<CR>", { desc = "Telescope find references" })
map("n", "<leader>fs", "<cmd>Telescope lsp_document_symbols<CR>", { desc = "Telescope find symbols" })
map("n", "<leader>ft", "<cmd>TodoTelescope<CR>", { desc = "Telescope find TODOs" })
map({ "n", "x" }, "<leader>sr", "<cmd>GrugFar<CR>", { desc = "Search and replace in project" })

---------------------------------------------------------------- lists
map("n", "<leader>ld", "<cmd>Trouble diagnostics toggle<CR>", { desc = "List problems in project" })
map("n", "<leader>lb", "<cmd>Trouble diagnostics toggle filter.buf=0<CR>", { desc = "List problems in file" })
map("n", "<leader>ls", "<cmd>Trouble symbols toggle<CR>", { desc = "List file outline" })

---------------------------------------------------------------- git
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
map("n", "<leader>gs", "<cmd>Gitsigns stage_hunk<CR>", { desc = "Git stage change" })
map("n", "<leader>gr", "<cmd>Gitsigns reset_hunk<CR>", { desc = "Git undo change" })
map("n", "<leader>gb", "<cmd>Gitsigns blame_line full=true<CR>", { desc = "Git blame line" })
map("n", "<leader>gd", "<cmd>Gitsigns diffthis<CR>", { desc = "Git diff file" })

---------------------------------------------------------------- test
local function test(fn)
  return function() fn(require "neotest") end
end
map("n", "<leader>tr", test(function(t) t.run.run() end), { desc = "Test run nearest" })
map("n", "<leader>tf", test(function(t) t.run.run(vim.fn.expand "%") end), { desc = "Test run file" })
map("n", "<leader>td", test(function(t) t.run.run { strategy = "dap" } end), { desc = "Test debug nearest" })
map("n", "<leader>ts", test(function(t) t.summary.toggle() end), { desc = "Test summary" })
map("n", "<leader>to", test(function(t) t.output.open { enter = true } end), { desc = "Test output" })

---------------------------------------------------------------- debug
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

---------------------------------------------------------------- sessions and switches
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

---------------------------------------------------------------- jump
map({ "n", "x", "o" }, "s", function() require("flash").jump() end, { desc = "Jump to letters" })
map({ "n", "x", "o" }, "S", function() require("flash").treesitter() end, { desc = "Jump select block" })

---------------------------------------------------------------- project
map("n", "<leader>rr", function() require("utils.scripts").pick() end, { desc = "Run project script" })
map("n", "<leader>gv", "<cmd>DiffviewOpen<CR>", { desc = "Git view all changes" })
map("n", "<leader>gh", "<cmd>DiffviewFileHistory %<CR>", { desc = "Git history of file" })
map("n", "<leader>gq", "<cmd>DiffviewClose<CR>", { desc = "Git close view" })
map("n", "<leader>wp", "<cmd>LivePreview start<CR>", { desc = "Web live preview" })
map("n", "<leader>wP", "<cmd>LivePreview close<CR>", { desc = "Web stop preview" })
map("n", "<leader>wr", function() require("utils.http").run() end, { desc = "Web send request" })
map("n", "<leader>wc", function() require("utils.http").copy() end, { desc = "Web copy request as curl" })
