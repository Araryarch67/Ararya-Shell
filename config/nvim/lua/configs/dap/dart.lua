-- Dart and Flutter: the debugger comes with them
local dap = require "dap"
local flutter, dart = vim.fn.executable "flutter" == 1, vim.fn.executable "dart" == 1
if not dart then
  return
end

dap.adapters.dart = { type = "executable", command = "dart", args = { "debug_adapter" }, options = { initialize_timeout_sec = 30 } }
dap.configurations.dart = {
  { name = "Dart: run this file", type = "dart", request = "launch", program = "${file}", cwd = "${workspaceFolder}" },
}
if flutter then
  dap.adapters.flutter = { type = "executable", command = "flutter", args = { "debug_adapter" }, options = { initialize_timeout_sec = 60 } }
  table.insert(dap.configurations.dart, {
    name = "Flutter: run the app", type = "flutter", request = "launch", program = "lib/main.dart", cwd = "${workspaceFolder}",
  })
end
