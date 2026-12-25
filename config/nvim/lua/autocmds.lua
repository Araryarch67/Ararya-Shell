require "nvchad.autocmds"

local autocmd = vim.api.nvim_create_autocmd
local group = vim.api.nvim_create_augroup("Ararya", { clear = true })

-- treesitter parsers with another name than the filetype
vim.treesitter.language.register("tsx", "typescriptreact")
vim.treesitter.language.register("javascript", "javascriptreact")
vim.treesitter.language.register("markdown", "mdx")
vim.treesitter.language.register("yaml", "yaml.docker-compose")

autocmd("TextYankPost", {
  group = group,
  callback = function()
    vim.hl.hl_op { timeout = 150 }
  end,
})

-- back to where the cursor was
autocmd("BufReadPost", {
  group = group,
  callback = function(args)
    local mark = vim.api.nvim_buf_get_mark(args.buf, '"')
    if vim.bo[args.buf].filetype ~= "gitcommit" and mark[1] > 0 and mark[1] <= vim.api.nvim_buf_line_count(args.buf) then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
})

-- reload files that changed outside (git, formatters)
autocmd({ "FocusGained", "TermLeave" }, {
  group = group,
  callback = function()
    if vim.bo.buftype == "" and vim.fn.getcmdwintype() == "" then
      vim.cmd "checktime"
    end
  end,
})

-- new colors at once when Ararya Shell changes its theme
require("utils.matugen").watch()

-- minified and very large files: no parsing, no language server, so they open at once
vim.filetype.add {
  pattern = {
    [".*"] = {
      function(path, buf)
        local size = path and buf and vim.fn.getfsize(path) or 0
        if size > 1500000 or size > 150000 and vim.fn.match(vim.fn.readfile(path, "", 3), "\\%3000c") >= 0 then
          return "bigfile"
        end
      end,
      { priority = math.huge },
    },
  },
}
autocmd("FileType", {
  group = group,
  pattern = "bigfile",
  callback = function(args)
    vim.b[args.buf].disable_autoformat = true
    vim.bo[args.buf].swapfile = false
    vim.opt_local.foldmethod = "manual"
    vim.notify "Large file: colors and language help are off"
  end,
})
