-- Finding things, and seeing them well
return {
  {
    "MagicDuck/grug-far.nvim",
    cmd = "GrugFar",
    config = function()
      dofile(vim.g.base46_cache .. "grug_far")
      require("grug-far").setup {}
    end,
  },

  {
    "folke/trouble.nvim",
    cmd = "Trouble",
    config = function()
      dofile(vim.g.base46_cache .. "trouble")
      require("trouble").setup { focus = true }
    end,
  },

  {
    "folke/todo-comments.nvim",
    event = "User FilePost",
    cmd = "TodoTelescope",
    dependencies = { "nvim-lua/plenary.nvim" },
    config = function()
      dofile(vim.g.base46_cache .. "todo")
      require("todo-comments").setup { signs = false }
    end,
  },

  {
    "MeanderingProgrammer/render-markdown.nvim",
    ft = "markdown",
    config = function()
      dofile(vim.g.base46_cache .. "render-markdown")
      require("render-markdown").setup {}
    end,
  },

  -- errors in a small card at the cursor instead of text that runs off the screen
  {
    "rachartier/tiny-inline-diagnostic.nvim",
    event = "LspAttach",
    config = function()
      dofile(vim.g.base46_cache .. "tiny-inline-diagnostic")
      require("tiny-inline-diagnostic").setup {
        preset = "modern",
        options = { multilines = { enabled = true }, show_source = { enabled = true } },
      }
    end,
  },

  -- the function or tag you are in stays at the top
  {
    "nvim-treesitter/nvim-treesitter-context",
    event = "User FilePost",
    opts = { max_lines = 3, multiline_threshold = 1 },
  },

  -- all changes of the project side by side, and the history of a file
  {
    "sindrets/diffview.nvim",
    cmd = { "DiffviewOpen", "DiffviewFileHistory" },
    config = function()
      dofile(vim.g.base46_cache .. "diffview")
      require("diffview").setup { enhanced_diff_hl = true }
    end,
  },

  -- what the first letter after space stands for
  {
    "folke/which-key.nvim",
    event = "VeryLazy", -- loaded by its first key, it would miss that one
    keys = function() return {} end,
    opts = {
      preset = "helix",
      spec = {
        { "<leader>c", group = "code" },
        { "<leader>d", group = "debug" },
        { "<leader>f", group = "find" },
        { "<leader>g", group = "git" },
        { "<leader>l", group = "lists" },
        { "<leader>q", group = "session" },
        { "<leader>r", group = "run" },
        { "<leader>s", group = "search" },
        { "<leader>t", group = "test" },
        { "<leader>u", group = "switches" },
        { "<leader>w", group = "web and windows" },
      },
    },
  },
}
