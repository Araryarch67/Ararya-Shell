-- Colors of the start page, from the theme in use: its names for colors, not fixed ones.
return function()
  local c = require("base46").get_theme_tb "base_30"
  local set = function(name, hl)
    vim.api.nvim_set_hl(0, name, hl)
  end
  for name, hl in pairs {
    DashRed = { fg = c.red },
    DashPink = { fg = c.pink },
    DashOrange = { fg = c.orange },
    DashPac = { fg = c.yellow },
    DashDot = { fg = c.sun },
    DashWall = { fg = c.one_bg3 },
    DashTitle = { fg = c.blue, bold = true },
    DashText = { fg = c.white },
    DashIcon = { fg = c.purple },
    DashKey = { fg = c.light_grey, bg = c.one_bg },
    DashDim = { fg = c.light_grey },
    DashOn = { fg = c.black, bg = c.blue, bold = true },
    DashCursor = { fg = c.black, bg = c.black, blend = 100, nocombine = true },
  } do
    set(name, hl)
  end
  -- Rara, and every pair of her colors that can be in one cell
  local rara = { DashRara = c.blue, DashEye = c.white, DashHole = c.black }
  for a, up in pairs(rara) do
    set(a, { fg = up })
    for b, down in pairs(rara) do
      if a ~= b then
        set(a .. "On" .. b, { fg = up, bg = down })
      end
    end
  end
end
