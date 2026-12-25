return {
  ------------------------------------------------------------ core
  {
    "stevearc/conform.nvim",
    event = "BufWritePre",
    cmd = "ConformInfo",
    opts = function()
      return require "configs.conform"
    end,
  },

  {
    "neovim/nvim-lspconfig",
    dependencies = { "b0o/SchemaStore.nvim" },
    config = function()
      require "configs.lspconfig"
    end,
  },

  {
    "nvim-treesitter/nvim-treesitter",
    opts = {
      ensure_installed = {
        "lua", "luadoc", "printf", "vim", "vimdoc", "query",
        "html", "css", "scss", "javascript", "typescript", "tsx", "jsdoc",
        "vue", "svelte", "astro", "php", "prisma", "graphql", "sql",
        "json", "yaml", "toml", "dockerfile", "bash", "regex",
        "markdown", "markdown_inline", "http",
        "diff", "gitcommit", "gitignore", "git_rebase",
      },
    },
  },

  {
    "nvim-tree/nvim-tree.lua",
    opts = {
      view = { width = 34 },
      git = { ignore = false },
      filters = { custom = { "^\\.git$" } },
      renderer = { group_empty = true },
    },
  },

  {
    "nvim-telescope/telescope.nvim",
    opts = { defaults = { file_ignore_patterns = { "^node_modules/", "^%.git/", "^dist/", "^%.next/" } } },
  },

  ------------------------------------------------------------ editing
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

  ------------------------------------------------------------ finding and seeing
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

  ------------------------------------------------------------ web
  -- HTML, Markdown and SVG in the browser, following what you type
  { "brianhuster/live-preview.nvim", cmd = "LivePreview" },

  { "folke/persistence.nvim", event = "BufReadPre", opts = {} },

  ------------------------------------------------------------ debugging and tests
  {
    "mfussenegger/nvim-dap",
    dependencies = { "rcarriga/nvim-dap-ui", "nvim-neotest/nvim-nio" },
    config = function()
      require "configs.dap"
    end,
  },

  {
    "nvim-neotest/neotest",
    dependencies = {
      "nvim-neotest/nvim-nio",
      "nvim-lua/plenary.nvim",
      "nvim-treesitter/nvim-treesitter",
      "marilari88/neotest-vitest",
      "nvim-neotest/neotest-jest",
    },
    config = function()
      dofile(vim.g.base46_cache .. "neotest")
      require("neotest").setup {
        adapters = { require "neotest-vitest", require "neotest-jest" {} },
        output = { open_on_run = false },
      }
    end,
  },
}
