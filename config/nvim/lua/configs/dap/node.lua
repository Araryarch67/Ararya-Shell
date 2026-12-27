-- JavaScript, TypeScript and the frameworks: Node, and pages in Firefox
local dap = require "dap"
local mason = vim.fn.stdpath "data" .. "/mason/bin/"

-- Node (also for .vscode/launch.json and neotest)
for _, name in ipairs { "pwa-node", "pwa-chrome", "node" } do
  dap.adapters[name] = function(cb, config)
    if config.type == "node" then
      config.type = "pwa-node"
    end
    cb {
      type = "server",
      host = "localhost",
      port = "${port}",
      executable = { command = mason .. "js-debug-adapter", args = { "${port}" } },
    }
  end
end

dap.adapters.firefox = { type = "executable", command = mason .. "firefox-debug-adapter" }

local skip = { "<node_internals>/**", "**/node_modules/**" }
local function ask_url()
  return coroutine.create(function(co)
    vim.ui.input({ prompt = "URL: ", default = "http://localhost:3000" }, function(url)
      coroutine.resume(co, url and url ~= "" and url or dap.ABORT)
    end)
  end)
end

local configs = {
  {
    name = "Node: run this file",
    type = "pwa-node",
    request = "launch",
    program = "${file}",
    cwd = "${workspaceFolder}",
    skipFiles = skip,
  },
  {
    name = "Node: tests of this file (vitest)",
    type = "pwa-node",
    request = "launch",
    program = "${workspaceFolder}/node_modules/vitest/vitest.mjs",
    args = { "run", "--no-file-parallelism", "${file}" },
    cwd = "${workspaceFolder}",
    console = "integratedTerminal",
    skipFiles = skip,
  },
  {
    name = "Node: npm run dev",
    type = "pwa-node",
    request = "launch",
    runtimeExecutable = "npm",
    runtimeArgs = { "run", "dev" },
    cwd = "${workspaceFolder}",
    console = "integratedTerminal",
    skipFiles = skip,
  },
  {
    name = "Node: attach to process (--inspect)",
    type = "pwa-node",
    request = "attach",
    processId = require("dap.utils").pick_process,
    cwd = "${workspaceFolder}",
    skipFiles = skip,
  },
  {
    name = "Browser: open in Firefox",
    type = "firefox",
    request = "launch",
    reAttach = false,
    url = ask_url,
    webRoot = "${workspaceFolder}",
    firefoxExecutable = vim.fn.exepath "firefox",
  },
}

for _, ft in ipairs { "javascript", "javascriptreact", "typescript", "typescriptreact", "vue", "svelte", "astro" } do
  dap.configurations[ft] = configs
end
