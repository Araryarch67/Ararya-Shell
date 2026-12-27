-- The debugger. One file for each kind of language here; <leader>dc starts, <F5> too.
-- A project can bring its own ways to start in .vscode/launch.json
dofile(vim.g.base46_cache .. "dap")

require "configs.dap.ui"
require "configs.dap.values"
for _, languages in ipairs { "node", "native", "dart", "python", "php", "go" } do
  require("configs.dap." .. languages)
end
