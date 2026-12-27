-- All options: https://github.com/NvChad/ui/blob/v3.0/lua/nvconfig.lua
---@type ChadrcConfig
local M = {}

M.base46 = {
  theme = "matugen", -- follows the wallpaper or theme of Ararya Shell; <leader>th picks another
  integrations = { "dap", "neotest", "trouble", "todo", "grug_far", "render-markdown", "flash", "diffview", "tiny-inline-diagnostic" },
  hl_override = {
    Comment = { italic = true },
    ["@comment"] = { italic = true },
  },
}

-- What is on it: lua/dash/items.lua
M.nvdash = { load_on_startup = true }

M.ui = {
  cmp = { style = "default", icons_left = true },
  statusline = { theme = "minimal", separator_style = "block" },
  tabufline = { bufwidth = 24 },
}

M.term = {
  float = { row = 0.08, col = 0.08, width = 0.84, height = 0.8, border = "rounded" },
}

-- What :MasonInstallAll adds to the language servers and formatters
M.mason = { pkgs = { "js-debug-adapter", "firefox-debug-adapter", "prettier" } }

return M
