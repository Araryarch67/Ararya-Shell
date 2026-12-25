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

M.nvdash = {
  load_on_startup = true,
  header = {
    "                        ",
    "      ▄▄▄██████▄▄▄      ",
    "    ▄██████████████▄    ",
    "   ██████████████████   ",
    "  ████  ▀█████  ▀█████  ",
    "  ████  ▄█████  ▄█████  ",
    "  ████████████████████  ",
    "  ████████████████████  ",
    "  ████████████████████  ",
    "  ██▀ ▀████▀▀████▀ ▀██  ",
    "  ▀     ▀▀    ▀▀     ▀  ",
    "                        ",
    "   Rara keeps the light  ",
    "                        ",
  },
  buttons = {
    { txt = "󰈞  Find file", keys = "ff", cmd = "Telescope find_files" },
    { txt = "󰋚  Recent files", keys = "fo", cmd = "Telescope oldfiles" },
    { txt = "󰈭  Find text", keys = "fw", cmd = "Telescope live_grep" },
    { txt = "󰑓  Continue here", keys = "qs", cmd = "lua require('persistence').load()" },
    { txt = "󰐊  Run a script", keys = "rr", cmd = "lua require('utils.scripts').pick()" },
    { txt = "󰊢  Git", keys = "gg", cmd = "lua require('nvchad.term').toggle { pos = 'float', id = 'lazygit', cmd = 'lazygit; exit' }" },
    { txt = "󰏘  Themes", keys = "th", cmd = "lua require('nvchad.themes').open()" },
    { txt = "󰌌  Shortcuts", keys = "ch", cmd = "NvCheatsheet" },
    { txt = "─", hl = "NvDashFooter", no_gap = true, rep = true },
    {
      txt = function()
        local s = require("lazy").stats()
        return ("󰒲  %d of %d plugins in %d ms"):format(s.loaded, s.count, s.startuptime)
      end,
      hl = "NvDashFooter",
      no_gap = true,
      content = "fit",
    },
    { txt = "─", hl = "NvDashFooter", no_gap = true, rep = true },
  },
}

M.ui = {
  cmp = { style = "default", icons_left = true },
  statusline = { theme = "minimal", separator_style = "round" },
  tabufline = { bufwidth = 24 },
}

M.term = {
  float = { row = 0.08, col = 0.08, width = 0.84, height = 0.8, border = "rounded" },
}

-- What :MasonInstallAll adds to the language servers and formatters
M.mason = { pkgs = { "js-debug-adapter", "firefox-debug-adapter", "prettier" } }

return M
