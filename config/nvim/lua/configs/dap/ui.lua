-- Signs, the panels around the code, and shortcuts that only work while something is being debugged
local dap, dapui = require "dap", require "dapui"

dapui.setup {
  icons = { expanded = "", collapsed = "", current_frame = "" },
  layouts = {
    {
      position = "left",
      size = 38,
      elements = { { id = "scopes", size = 0.5 }, { id = "stacks", size = 0.25 }, { id = "breakpoints", size = 0.15 }, { id = "watches", size = 0.1 } },
    },
    { position = "bottom", size = 11, elements = { { id = "console", size = 0.6 }, { id = "repl", size = 0.4 } } },
  },
}

for name, sign in pairs {
  DapBreakpoint = "●", DapBreakpointCondition = "◆", DapLogPoint = "󰛿", DapBreakpointRejected = "○",
} do
  vim.fn.sign_define(name, { text = sign, texthl = name })
end
vim.fn.sign_define("DapStopped", { text = "▶", texthl = "DapStopped", linehl = "Visual" })

local keys = {
  { "K", function() require("dap.ui.widgets").hover() end, "Debug value under cursor" },
  { "<Down>", dap.step_over, "Debug step over" },
  { "<Right>", dap.step_into, "Debug step into" },
  { "<Left>", dap.step_out, "Debug step out" },
}
local before = {} -- what those keys did, to put it back

dap.listeners.after.event_initialized.ararya = function()
  dapui.open()
  if #before == 0 then
    for i, k in ipairs(keys) do
      before[i] = vim.fn.maparg(k[1], "n", false, true)
      vim.keymap.set("n", k[1], k[2], { desc = k[3] })
    end
  end
end

local function done()
  for i, k in ipairs(keys) do
    if before[i] then
      pcall(vim.keymap.del, "n", k[1])
      if before[i].lhs and before[i].buffer == 0 then
        vim.fn.mapset("n", false, before[i])
      end
    end
  end
  before = {}
end
-- the panels stay after an error, so you can read what it said
dap.listeners.before.event_exited.ararya = function(_, body)
  done()
  if not body or body.exitCode == 0 then
    dapui.close()
  else
    vim.notify("The program ended with code " .. tostring(body.exitCode) .. ". <leader>du closes the panels", vim.log.levels.WARN)
  end
end
dap.listeners.before.event_terminated.ararya = done
dap.listeners.before.disconnect.ararya = function()
  done()
  dapui.close()
end
