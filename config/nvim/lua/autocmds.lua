require "nvchad.autocmds"

local autocmd = vim.api.nvim_create_autocmd
local group = vim.api.nvim_create_augroup("Ararya", { clear = true })

-- treesitter parsers with another name than the filetype
vim.treesitter.language.register("tsx", "typescriptreact")
vim.treesitter.language.register("javascript", "javascriptreact")
vim.treesitter.language.register("markdown", "mdx")
vim.treesitter.language.register("yaml", "yaml.docker-compose")
if not pcall(vim.treesitter.language.add, "blade") or not vim.treesitter.language.add "blade" then
  vim.treesitter.language.register("html", "blade")
end

-- a language without a parser gets the plain colors of Vim, instead of none
autocmd("FileType", {
  group = group,
  callback = function(args)
    vim.schedule(function()
      local buf, ft = args.buf, args.match
      if not vim.api.nvim_buf_is_loaded(buf) or vim.bo[buf].buftype ~= "" or vim.b[buf].current_syntax or ft == "bigfile" then
        return
      end
      if not vim.treesitter.highlighter.active[buf] then
        vim.api.nvim_buf_call(buf, function()
          vim.cmd("runtime! syntax/" .. ft:match "^[%w_]+" .. ".vim")
        end)
      end
    end)
  end,
})

-- the other places of the word under the cursor
autocmd("LspAttach", {
  group = group,
  callback = function(args)
    local client = vim.lsp.get_client_by_id(args.data.client_id)
    if not client or not client:supports_method("textDocument/documentHighlight", args.buf) or vim.b[args.buf].ararya_words then
      return
    end
    vim.b[args.buf].ararya_words = true
    autocmd("CursorHold", { group = group, buffer = args.buf, callback = vim.lsp.buf.document_highlight })
    autocmd({ "CursorMoved", "InsertEnter", "BufLeave" }, { group = group, buffer = args.buf, callback = vim.lsp.buf.clear_references })
  end,
})

-- folders that are not there yet are made when you save
autocmd("BufWritePre", {
  group = group,
  callback = function(args)
    if vim.bo[args.buf].buftype == "" and not args.match:find "^%a[%w+.-]+://" then
      vim.fn.mkdir(vim.fn.fnamemodify(args.match, ":p:h"), "p")
    end
  end,
})

-- windows keep their share when the terminal changes size
autocmd("VimResized", {
  group = group,
  callback = function()
    local tab = vim.api.nvim_get_current_tabpage()
    vim.cmd "tabdo wincmd ="
    vim.api.nvim_set_current_tabpage(tab)
  end,
})

-- % also jumps between an opening and its closing tag
autocmd("User", {
  group = group,
  pattern = "FilePost",
  once = true,
  command = "packadd matchit",
})
autocmd("FileType", {
  group = group,
  pattern = "blade",
  command = "setlocal commentstring={{--\\ %s\\ --}}",
})

-- text reads like text, and windows that only show something close with q
autocmd("FileType", {
  group = group,
  pattern = { "markdown", "mdx", "gitcommit", "text" },
  callback = function()
    vim.opt_local.wrap = true
    vim.opt_local.linebreak = true
  end,
})
autocmd("FileType", {
  group = group,
  pattern = { "help", "qf", "checkhealth", "man", "nvim-undotree", "startuptime", "gitsigns-blame" },
  callback = function(args)
    vim.keymap.set("n", "q", "<cmd>close<CR>", { buffer = args.buf, silent = true, desc = "General close window" })
  end,
})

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
