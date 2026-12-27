-- Go, with Delve
local dap = require "dap"

dap.adapters.go = function(cb)
  if vim.fn.executable "dlv" == 1 then
    return cb { type = "server", port = "${port}", executable = { command = "dlv", args = { "dap", "-l", "127.0.0.1:${port}" } } }
  end
  vim.notify("Go needs Delve for this: :MasonInstall delve", vim.log.levels.WARN)
end
dap.configurations.go = {
  { name = "Go: run this package", type = "go", request = "launch", program = "${fileDirname}" },
  { name = "Go: tests of this package", type = "go", request = "launch", mode = "test", program = "${fileDirname}" },
}
