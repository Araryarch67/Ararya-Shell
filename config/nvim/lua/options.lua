require "nvchad.options"

local o = vim.o
o.relativenumber = true
o.cursorlineopt = "both"
o.scrolloff = 6
o.wrap = false
o.confirm = true
o.inccommand = "split"
o.smoothscroll = true
o.breakindent = true -- wrapped lines keep their indent
o.virtualedit = "block"
o.jumpoptions = "stack,view"
vim.opt.diffopt:append { "algorithm:histogram", "indent-heuristic", "linematch:60" }

-- folds follow the code and all start open: zc closes, zo opens, zM closes all, zR opens all
o.foldmethod = "expr"
o.foldexpr = "v:lua.vim.treesitter.foldexpr()"
o.foldlevelstart = 99
o.foldtext = ""
vim.opt.fillchars:append { fold = "·", diff = "╱" }

vim.filetype.add {
  filename = {
    [".prettierrc"] = "json",
    [".babelrc"] = "json",
    ["docker-compose.yml"] = "yaml.docker-compose",
    ["docker-compose.yaml"] = "yaml.docker-compose",
    ["compose.yml"] = "yaml.docker-compose",
    ["compose.yaml"] = "yaml.docker-compose",
  },
  extension = { http = "http", rest = "http" },
  pattern = {
    ["%.env%..*"] = "sh",
    ["tsconfig.*%.json"] = "jsonc",
  },
}
