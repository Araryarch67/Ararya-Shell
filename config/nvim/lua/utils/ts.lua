-- TypeScript 7+ (native) brings its own language server: `tsc --lsp`.
-- TypeScript 5/6 and Vue projects use vtsls. This module decides which one.
local M = {}

local function find_up(start, rel)
  for dir in vim.fs.parents(vim.fs.joinpath(start, "x")) do
    local path = vim.fs.joinpath(dir, rel)
    if vim.uv.fs_stat(path) then
      return path
    end
  end
end

--- Path of the project's own `tsc` when it is version 7 or newer, otherwise nil.
M.native_bin = function(bufnr)
  if vim.bo[bufnr].filetype == "vue" then
    return
  end
  local name = vim.api.nvim_buf_get_name(bufnr)
  local start = name ~= "" and vim.fs.dirname(name) or vim.fn.getcwd()

  local pkg = find_up(start, "node_modules/typescript/package.json")
  if not pkg or find_up(start, "node_modules/vue/package.json") then
    return
  end

  local ok, json = pcall(function()
    return vim.json.decode(table.concat(vim.fn.readfile(pkg), "\n"))
  end)
  local major = ok and tonumber(tostring(json.version):match "^(%d+)")
  local bin = vim.fs.joinpath(vim.fs.dirname(pkg), "bin/tsc")
  if major and major >= 7 and vim.uv.fs_stat(bin) then
    return bin
  end
end

--- The TypeScript 5 library that comes with vtsls, for the Astro server.
M.bundled_tsdk = function()
  local base = vim.fn.stdpath "data" .. "/mason/packages/vtsls/node_modules/"
  for _, p in ipairs { "typescript/lib", "@vtsls/language-service/node_modules/typescript/lib" } do
    if vim.uv.fs_stat(base .. p .. "/tsserverlibrary.js") then
      return base .. p
    end
  end
end

return M
