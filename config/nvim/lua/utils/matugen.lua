-- Keeps the colors the same as in Ararya Shell: at the start, and while Neovim is open.
local M = {}

local function changed(path)
  local s = vim.uv.fs_stat(path)
  return s and s.mtime.sec + s.mtime.nsec / 1e9 or 0
end

--- Colors are kept ready in a cache. Makes it again when the theme or chadrc.lua is newer, or a part is missing.
M.refresh = function()
  local lua, cache = vim.fn.stdpath "config" .. "/lua/", vim.g.base46_cache
  local made = changed(cache .. "defaults")
  local old = math.max(changed(lua .. "themes/matugen.lua"), changed(lua .. "chadrc.lua")) > made
  for _, name in ipairs(require("nvconfig").base46.integrations) do
    old = old or not vim.uv.fs_stat(cache .. name)
  end
  if old then
    pcall(function()
      require("base46").load_all_highlights()
    end)
  end
end

M.watch = function()
  local dir = vim.fn.stdpath "config" .. "/lua/themes"
  local watcher, timer = vim.uv.new_fs_event(), vim.uv.new_timer()
  if not (watcher and timer) then
    return
  end

  watcher:start(dir, {}, function(err, name)
    if err or name ~= "matugen.lua" then
      return
    end
    timer:start(200, 0, function()
      vim.schedule(function()
        if require("nvconfig").base46.theme == "matugen" then
          pcall(function()
            require("base46").load_all_highlights()
          end)
        end
      end)
    end)
  end)
end

return M
