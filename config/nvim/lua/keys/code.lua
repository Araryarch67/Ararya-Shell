local map = vim.keymap.set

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
map("n", "]e", function() vim.diagnostic.jump { count = 1, severity = "ERROR" } end, { desc = "Code next error" })
map("n", "[e", function() vim.diagnostic.jump { count = -1, severity = "ERROR" } end, { desc = "Code previous error" })
map("n", "<leader>fr", "<cmd>Telescope lsp_references<CR>", { desc = "Telescope find references" })
map("n", "<leader>fs", "<cmd>Telescope lsp_document_symbols<CR>", { desc = "Telescope find symbols" })
map("n", "<leader>fS", "<cmd>Telescope lsp_dynamic_workspace_symbols<CR>", { desc = "Telescope find symbols in project" })
map("x", "<leader>fw", "<cmd>Telescope grep_string<CR>", { desc = "Telescope find selection" })
map("n", "<leader>f.", "<cmd>Telescope resume<CR>", { desc = "Telescope last search again" })
map("n", "<leader>fk", "<cmd>Telescope keymaps<CR>", { desc = "Telescope find shortcuts" })
map("n", "<leader>ft", "<cmd>TodoTelescope<CR>", { desc = "Telescope find TODOs" })
map({ "n", "x" }, "<leader>sr", "<cmd>GrugFar<CR>", { desc = "Search and replace in project" })
