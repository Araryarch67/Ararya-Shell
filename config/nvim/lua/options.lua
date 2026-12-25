require "nvchad.options"

local o = vim.o
o.relativenumber = true
o.cursorlineopt = "both"
o.scrolloff = 6
o.wrap = false
o.confirm = true
o.inccommand = "split"

vim.filetype.add {
  filename = {
    [".prettierrc"] = "json",
    [".babelrc"] = "json",
    ["docker-compose.yml"] = "yaml.docker-compose",
    ["docker-compose.yaml"] = "yaml.docker-compose",
    ["compose.yml"] = "yaml.docker-compose",
    ["compose.yaml"] = "yaml.docker-compose",
  },
  pattern = {
    ["%.env%..*"] = "sh",
    ["tsconfig.*%.json"] = "jsonc",
  },
}
