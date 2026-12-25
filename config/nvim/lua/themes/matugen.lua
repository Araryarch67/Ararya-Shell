-- Made by matugen. Template: ~/.config/matugen/templates/nvim.lua
local M = {}

M.base_30 = {
  white = "#dadada",
  darker_black = "#1a2225",
  black = "#141b1e",
  black2 = "#1a2225",
  one_bg = "#232a2d",
  one_bg2 = "#2d3437",
  one_bg3 = "#3b4244",
  grey = "#3b4244",
  grey_fg = "#7c8584",
  grey_fg2 = "#7c8584",
  light_grey = "#7c8584",
  line = "#2d3437",
  statusline_bg = "#141b1e",
  lightbg = "#2d3437",
  pmenu_bg = "#67b0e8",
  folder_bg = "#67b0e8",
  blue = "#67b0e8",
  nord_blue = "#67b0e8",
  purple = "#c47fd5",
  dark_purple = "#c47fd5",
  cyan = "#6cbfbf",
  -- fixed, the same as in kitty, so errors and diffs stay clear
  red = "#e57474",
  baby_pink = "#e57474",
  pink = "#c47fd5",
  green = "#8ccf7e",
  vibrant_green = "#8ccf7e",
  yellow = "#e5c76b",
  sun = "#e5c76b",
  orange = "#ef9d6b",
  teal = "#6cbfbf",
}

M.base_16 = {
  base00 = "#141b1e",
  base01 = "#232a2d",
  base02 = "#3b4244",
  base03 = "#3b4244",
  base04 = "#7c8584",
  base05 = "#dadada",
  base06 = "#dadada",
  base07 = "#dadada",
  base08 = "#b3b9b8",
  base09 = "#ef9d6b",
  base0A = "#e5c76b",
  base0B = "#8ccf7e",
  base0C = "#6cbfbf",
  base0D = "#67b0e8",
  base0E = "#c47fd5",
  base0F = "#7c8584",
}

-- base08 dibuat netral (nama variabel), jadi pesan error diberi merah di sini
M.polish_hl = {
  defaults = {
    ErrorMsg = { fg = "#e57474" },
    WarningMsg = { fg = "#e5c76b" },
    Error = { fg = "#141b1e", bg = "#e57474" },
    PmenuSel = { fg = "#141b1e" },
  },
  treesitter = {
    ["@tag"] = { fg = "#67b0e8" },
    ["@tag.attribute"] = { fg = "#e5c76b" },
    ["@tag.delimiter"] = { fg = "#7c8584" },
  },
}

M.type = "dark"

return require("base46").override_theme(M, "matugen")
