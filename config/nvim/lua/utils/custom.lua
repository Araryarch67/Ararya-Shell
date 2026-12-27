-- Your own things go in ~/.config/nvim/lua/custom/. Updates of Ararya Shell leave that folder alone.
--   custom/init.lua      options, shortcuts, autocommands; runs last
--   custom/plugins.lua   more plugins, as a list for lazy.nvim
local M = {}

local dir = vim.fn.stdpath "config" .. "/lua/custom"

M.load = function()
  if vim.uv.fs_stat(dir .. "/init.lua") then
    local ok, err = pcall(require, "custom")
    if not ok then
      vim.notify("lua/custom/init.lua: " .. err, vim.log.levels.ERROR)
    end
  end
end

M.plugins = function()
  return vim.uv.fs_stat(dir .. "/plugins.lua") and { import = "custom.plugins" } or {}
end

return M
