-- Moving and changing text
return {
  {
    "saghen/blink.cmp",
    opts = function(_, opts)
      return vim.tbl_deep_extend("force", opts, require "configs.blink")
    end,
  },

  { "windwp/nvim-ts-autotag", event = "User FilePost", opts = {} },
  { "folke/ts-comments.nvim", event = "User FilePost", opts = {} },
  -- two letters and a label, and the cursor is there
  {
    "folke/flash.nvim",
    event = "User FilePost",
    config = function()
      dofile(vim.g.base46_cache .. "flash")
      require("flash").setup { modes = { search = { enabled = false }, char = { jump_labels = true } } }
    end,
  },
  { "kylechui/nvim-surround", event = "User FilePost", opts = {} },

  {
    "nvim-treesitter/nvim-treesitter-textobjects",
    branch = "main",
    event = "User FilePost",
    config = function()
      require("nvim-treesitter-textobjects").setup { select = { lookahead = true }, move = { set_jumps = true } }
      local select, move = require "nvim-treesitter-textobjects.select", require "nvim-treesitter-textobjects.move"
      for key, obj in pairs { f = "function", c = "class", a = "parameter" } do
        for side, scope in pairs { a = "outer", i = "inner" } do
          vim.keymap.set({ "x", "o" }, side .. key, function()
            select.select_textobject("@" .. obj .. "." .. scope, "textobjects")
          end, { desc = scope .. " " .. obj })
        end
      end
      vim.keymap.set({ "n", "x", "o" }, "]f", function()
        move.goto_next_start("@function.outer", "textobjects")
      end, { desc = "Jump next function" })
      vim.keymap.set({ "n", "x", "o" }, "[f", function()
        move.goto_previous_start("@function.outer", "textobjects")
      end, { desc = "Jump previous function" })
    end,
  },

  -- moving or renaming a file in the tree also fixes the imports
  {
    "antosha417/nvim-lsp-file-operations",
    ft = "NvimTree",
    dependencies = { "nvim-lua/plenary.nvim", "nvim-tree/nvim-tree.lua" },
    main = "lsp-file-operations",
    opts = { auto_save = true },
  },
}
