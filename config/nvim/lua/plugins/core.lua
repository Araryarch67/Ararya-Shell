-- Formatting, language servers, parsers, the file tree and the picker
return {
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
        "markdown", "markdown_inline", "http", "blade",
        "python", "rust", "go", "dart", "c", "cpp",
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
}
