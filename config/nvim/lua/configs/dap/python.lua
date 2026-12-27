-- Python, with debugpy from the project, from Mason or from the system
local dap = require "dap"

--- The Python of the project
local function python()
  local env = vim.env.VIRTUAL_ENV
  for _, dir in ipairs { env or "", (vim.fs.root(0, { ".venv", "venv" }) or "") .. "/.venv", (vim.fs.root(0, { "venv" }) or "") .. "/venv" } do
    if dir ~= "" and vim.fn.executable(dir .. "/bin/python") == 1 then
      return dir .. "/bin/python"
    end
  end
  return "python3"
end

local mason = vim.fn.stdpath "data" .. "/mason/packages/debugpy/venv/bin/python"
dap.adapters.python = function(cb)
  for _, bin in ipairs { mason, python(), "python3" } do
    if vim.fn.executable(bin) == 1 and vim.system({ bin, "-c", "import debugpy" }):wait().code == 0 then
      return cb { type = "executable", command = bin, args = { "-m", "debugpy.adapter" } }
    end
  end
  vim.notify("Python needs debugpy for this: :MasonInstall debugpy", vim.log.levels.WARN)
end

dap.configurations.python = {
  { name = "Python: run this file", type = "python", request = "launch", program = "${file}", cwd = "${workspaceFolder}", python = python, console = "integratedTerminal" },
  { name = "Python: tests of this file", type = "python", request = "launch", module = "pytest", args = { "${file}" }, cwd = "${workspaceFolder}", python = python, console = "integratedTerminal" },
  { name = "Django: runserver", type = "python", request = "launch", program = "${workspaceFolder}/manage.py", args = { "runserver", "--noreload" }, django = true, python = python, console = "integratedTerminal" },
}
