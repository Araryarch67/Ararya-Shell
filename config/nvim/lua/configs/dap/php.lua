-- PHP and Laravel, with Xdebug. It only runs for what you start here, so your sites stay as fast as they are
local dap = require "dap"

local adapter = vim.fn.stdpath "data" .. "/mason/bin/php-debug-adapter"
dap.adapters.php = function(cb)
  if vim.fn.executable(adapter) == 1 then
    return cb { type = "executable", command = adapter }
  end
  vim.notify("PHP needs an adapter for this: :MasonInstall php-debug-adapter", vim.log.levels.WARN)
end

-- turned on already in php.ini? Loading it twice gives a warning
local function xdebug()
  local args = { "-dxdebug.mode=debug", "-dxdebug.start_with_request=yes", "-dxdebug.client_port=${port}" }
  if not vim.system({ "php", "-m" }, { text = true }):wait().stdout:lower():find "xdebug" then
    table.insert(args, 1, "-dzend_extension=xdebug")
  end
  return args
end

local function run(name, more)
  return vim.tbl_extend("force", { name = name, type = "php", request = "launch", port = 0, cwd = "${workspaceFolder}", runtimeArgs = xdebug }, more)
end
dap.configurations.php = {
  run("PHP: run this file", { program = "${file}" }),
  run("Laravel: artisan serve", { program = "${workspaceFolder}/artisan", args = { "serve", "--no-reload" } }),
  run("Laravel: tests of this file", { program = "${workspaceFolder}/artisan", args = { "test", "${file}" } }),
  { name = "PHP: wait for Xdebug on port 9003", type = "php", request = "launch", port = 9003 },
}
dap.configurations.blade = dap.configurations.php
