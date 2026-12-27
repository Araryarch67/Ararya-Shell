-- What the start page offers. `keys` work there without the leader.
return {
  { icon = "󰈞", text = "Find file", keys = "ff", run = "Telescope find_files" },
  { icon = "󰋚", text = "Recent files", keys = "fo", run = "Telescope oldfiles" },
  { icon = "󰈭", text = "Find text", keys = "fw", run = "Telescope live_grep" },
  { icon = "󰑓", text = "Continue here", keys = "qs", run = "lua require('persistence').load()" },
  { icon = "󰐊", text = "Run a script", keys = "rr", run = "lua require('utils.scripts').pick()" },
  { icon = "󰊢", text = "Git", keys = "gg", run = "lua require('nvchad.term').toggle { pos = 'float', id = 'lazygit', cmd = 'lazygit; exit' }" },
  { icon = "󰏘", text = "Themes", keys = "th", run = "lua require('nvchad.themes').open()" },
  { icon = "󰌌", text = "Shortcuts", keys = "ch", run = "NvCheatsheet" },
}
