-- Watches lua/themes/matugen.lua and loads the colors again when they change.
local M = {}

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
