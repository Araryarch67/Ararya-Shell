-- Suggestions while you type, also after : and /. Up and Down choose everywhere, Tab still works too.
local up = { "select_prev", "fallback" }
local down = { "select_next", "fallback" }

return {
  -- in the command line the names are enough
  completion = {
    menu = {
      draw = {
        columns = function(ctx)
          return ctx.mode == "cmdline" and { { "label" } } or { { "kind_icon" }, { "label" }, { "kind" } }
        end,
      },
    },
  },

  keymap = { ["<Up>"] = up, ["<Down>"] = down },

  cmdline = {
    enabled = true,
    keymap = {
      preset = "cmdline",
      ["<Up>"] = up, -- without a menu: older commands, as always
      ["<Down>"] = down,
      ["<Left>"] = { "fallback" },
      ["<Right>"] = { "fallback" },
    },
    completion = {
      -- nothing is chosen for you, so Enter runs exactly what you typed
      list = { selection = { preselect = false, auto_insert = true } },
      menu = {
        auto_show = function()
          local line = vim.fn.getcmdline()
          if vim.fn.getcmdtype() == ":" then
            return line:find "%a" ~= nil -- not for :12
          end
          return #line > 1
        end,
      },
      ghost_text = { enabled = false },
    },
  },
}
