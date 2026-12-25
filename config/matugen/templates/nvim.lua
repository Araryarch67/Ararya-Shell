-- Made by matugen. Template: ~/.config/matugen/templates/nvim.lua
local M = {}

M.base_30 = {
  white = "{{colors.on_surface.default.hex}}",
  darker_black = "{{colors.surface_container_low.default.hex}}",
  black = "{{colors.surface_container_lowest.default.hex}}",
  black2 = "{{colors.surface_container_low.default.hex}}",
  one_bg = "{{colors.surface_container.default.hex}}",
  one_bg2 = "{{colors.surface_container_high.default.hex}}",
  one_bg3 = "{{colors.surface_container_highest.default.hex}}",
  grey = "{{colors.outline_variant.default.hex}}",
  grey_fg = "{{colors.outline.default.hex}}",
  grey_fg2 = "{{colors.outline.default.hex}}",
  light_grey = "{{colors.outline.default.hex}}",
  line = "{{colors.surface_container_high.default.hex}}",
  statusline_bg = "{{colors.surface_container_lowest.default.hex}}",
  lightbg = "{{colors.surface_container_high.default.hex}}",
  pmenu_bg = "{{colors.primary.default.hex}}",
  folder_bg = "{{colors.primary.default.hex}}",
  blue = "{{colors.primary.default.hex}}",
  nord_blue = "{{colors.primary.default.hex}}",
  purple = "{{colors.tertiary.default.hex}}",
  dark_purple = "{{colors.tertiary.default.hex}}",
  cyan = "{{colors.secondary.default.hex}}",
  -- fixed, the same as in kitty, so errors and diffs stay clear
  red = "#e5787a",
  baby_pink = "#f09a9b",
  pink = "#e79bb8",
  green = "#93c79a",
  vibrant_green = "#aed8b3",
  yellow = "#e0bd84",
  sun = "#ecd2a6",
  orange = "#e3a37d",
  teal = "#86c5bd",
}

M.base_16 = {
  base00 = "{{colors.surface_container_lowest.default.hex}}",
  base01 = "{{colors.surface_container.default.hex}}",
  base02 = "{{colors.surface_container_highest.default.hex}}",
  base03 = "{{colors.outline_variant.default.hex}}",
  base04 = "{{colors.outline.default.hex}}",
  base05 = "{{colors.on_surface.default.hex}}",
  base06 = "{{colors.on_surface.default.hex}}",
  base07 = "{{colors.on_surface.default.hex}}",
  base08 = "{{colors.on_surface_variant.default.hex}}",
  base09 = "#e3a37d",
  base0A = "#e0bd84",
  base0B = "#93c79a",
  base0C = "#86c5bd",
  base0D = "{{colors.primary.default.hex}}",
  base0E = "{{colors.tertiary.default.hex}}",
  base0F = "{{colors.outline.default.hex}}",
}

-- base08 dibuat netral (nama variabel), jadi pesan error diberi merah di sini
M.polish_hl = {
  defaults = {
    ErrorMsg = { fg = "#e5787a" },
    WarningMsg = { fg = "#e0bd84" },
    Error = { fg = "{{colors.surface_container_lowest.default.hex}}", bg = "#e5787a" },
    PmenuSel = { fg = "{{colors.on_primary.default.hex}}" },
  },
  treesitter = {
    ["@tag"] = { fg = "{{colors.primary.default.hex}}" },
    ["@tag.attribute"] = { fg = "#e0bd84" },
    ["@tag.delimiter"] = { fg = "{{colors.outline.default.hex}}" },
  },
}

M.type = "dark"

return require("base46").override_theme(M, "matugen")
