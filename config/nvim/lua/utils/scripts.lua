-- Runs a script of package.json, a Makefile target or the usual command of the project in a terminal.
local M = {}

local locks = {
  { "pnpm-lock.yaml", "pnpm run " },
  { "bun.lock", "bun run " },
  { "bun.lockb", "bun run " },
  { "yarn.lock", "yarn run " },
  { "deno.lock", "deno task " },
}

--- What the project around `path` can run: { name, cmd, note }
M.list = function(path)
  local out = {}
  local root = vim.fs.root(path, { "package.json" })
  if root then
    local ok, json = pcall(function()
      return vim.json.decode(table.concat(vim.fn.readfile(root .. "/package.json"), "\n"))
    end)
    local run = "npm run "
    for _, l in ipairs(locks) do
      -- in a monorepo the lock file is higher up
      if vim.fs.root(root, { l[1] }) then
        run = l[2]
        break
      end
    end
    for name, note in pairs(ok and type(json.scripts) == "table" and json.scripts or {}) do
      out[#out + 1] = { name = name, cmd = run .. vim.fn.shellescape(name), note = note, dir = root }
    end
    table.sort(out, function(a, b)
      return a.name < b.name
    end)
  end
  local function add(marker, list)
    local dir = vim.fs.root(path, marker)
    for _, c in ipairs(dir and list or {}) do
      out[#out + 1] = { name = c, cmd = c, note = marker[1], dir = dir }
    end
  end
  add({ "Cargo.toml" }, { "cargo run", "cargo test", "cargo clippy" })
  add({ "go.mod" }, { "go run .", "go test ./..." })
  add({ "artisan" }, { "php artisan serve", "php artisan test", "php artisan migrate" })
  add({ "manage.py" }, { "python manage.py runserver", "python manage.py test" })
  add({ "pubspec.yaml" }, { "flutter run", "flutter test" })
  local make = vim.fs.root(path, { "Makefile" })
  if make then
    for _, line in ipairs(vim.fn.readfile(make .. "/Makefile", "", 400)) do
      local t = line:match "^([%w_-]+):[^=]*$" or line:match "^([%w_-]+):$"
      if t then
        out[#out + 1] = { name = "make " .. t, cmd = "make " .. t, note = "Makefile", dir = make }
      end
    end
  end
  return out
end

M.run = function(s)
  require("nvchad.term").runner {
    pos = "sp",
    id = "script " .. s.name,
    cmd = "cd " .. vim.fn.shellescape(s.dir) .. " && " .. s.cmd,
    clear_cmd = false,
  }
end

M.pick = function()
  local name = vim.api.nvim_buf_get_name(0)
  local list = M.list(vim.bo.buftype == "" and name ~= "" and name or vim.uv.cwd())
  if #list == 0 then
    vim.notify "Nothing to run in this project"
    return
  end
  local conf, state, actions = require("telescope.config").values, require "telescope.actions.state", require "telescope.actions"
  require("telescope.pickers")
    .new(require("telescope.themes").get_dropdown { previewer = false }, {
      prompt_title = "Run",
      finder = require("telescope.finders").new_table {
        results = list,
        entry_maker = function(s)
          return { value = s, ordinal = s.name .. " " .. s.note, display = s.name .. "   " .. s.note:sub(1, 60) }
        end,
      },
      sorter = conf.generic_sorter {},
      attach_mappings = function(buf)
        actions.select_default:replace(function()
          local s = state.get_selected_entry()
          actions.close(buf)
          if s then
            M.run(s.value)
          end
        end)
        return true
      end,
    })
    :find()
end

return M
