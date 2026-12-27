-- C, C++, Rust and Zig, with lldb or gdb
local dap = require "dap"

local has = function(bin) return vim.fn.executable(bin) == 1 end
-- they would look on the internet for symbols of the system libraries at every start, which takes 10 seconds
local offline = { env = vim.tbl_extend("force", vim.fn.environ(), { DEBUGINFOD_URLS = "" }) }
if has "lldb-dap" then
  dap.adapters.native = { type = "executable", command = "lldb-dap", options = offline }
elseif has "gdb" then
  dap.adapters.native = { type = "executable", command = "gdb", args = { "--interpreter=dap" }, options = offline }
else
  return
end

--- Runs something that builds, and goes on with what `pick` makes of its output
local function build(cmd, dir, pick)
  return coroutine.create(function(co)
    vim.notify "Building…"
    vim.system(cmd, { cwd = dir, text = true }, vim.schedule_wrap(function(r)
      if r.code ~= 0 then
        vim.fn.setqflist({}, " ", { title = table.concat(cmd, " "), lines = vim.split(r.stderr, "\n") })
        vim.cmd "botright copen"
        vim.notify("It does not build. The errors are in the list", vim.log.levels.ERROR)
        return coroutine.resume(co, dap.ABORT)
      end
      pick(r.stdout, function(program)
        coroutine.resume(co, program or dap.ABORT)
      end)
    end))
  end)
end

local function choose(list, go)
  if #list < 2 then
    return go(list[1])
  end
  vim.ui.select(list, { prompt = "Which program?", format_item = vim.fs.basename }, go)
end

local function cargo(...)
  local cmd = { "cargo", ... }
  table.insert(cmd, "--message-format=json-render-diagnostics")
  return function()
    local root = vim.fs.root(0, "Cargo.toml") or vim.fn.getcwd()
    return build(cmd, root, function(out, go)
      local found = {}
      for line in out:gmatch "[^\n]+" do
        local ok, m = pcall(vim.json.decode, line, { luanil = { object = true } })
        if ok and m.reason == "compiler-artifact" and m.executable then
          found[#found + 1] = m.executable
        end
      end
      if #found == 0 then
        vim.notify "This package has no program to run"
      end
      choose(found, go)
    end)
  end
end

local function this_file()
  local file = vim.api.nvim_buf_get_name(0)
  local cc = vim.bo.filetype == "c" and (has "cc" and "cc" or "clang") or (has "c++" and "c++" or "clang++")
  local out = vim.fn.stdpath "cache" .. "/debug-" .. vim.fn.fnamemodify(file, ":t:r")
  vim.cmd "silent update"
  return build({ cc, "-g", "-O0", file, "-o", out }, vim.fs.dirname(file), function(_, go)
    go(out)
  end)
end

local function program()
  return coroutine.create(function(co)
    vim.ui.input({ prompt = "Program: ", default = vim.fn.getcwd() .. "/", completion = "file" }, function(p)
      coroutine.resume(co, p and p ~= "" and vim.fn.executable(p) == 1 and p or dap.ABORT)
    end)
  end)
end

local function start(name, what)
  return { name = name, type = "native", request = "launch", program = what, cwd = "${workspaceFolder}", stopOnEntry = false }
end
local other = start("Run a program that is built already", program)
local attach = { name = "Attach to a running program", type = "native", request = "attach", pid = require("dap.utils").pick_process }

dap.configurations.rust = {
  start("Rust: build and run", cargo "build"),
  start("Rust: build and run the tests", cargo("test", "--no-run")),
  other,
  attach,
}
dap.configurations.c = { start("Build and run this file", this_file), other, attach }
dap.configurations.cpp = dap.configurations.c
dap.configurations.zig = { other, attach }
