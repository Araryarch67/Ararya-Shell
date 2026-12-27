-- Debugger and tests
return {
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
