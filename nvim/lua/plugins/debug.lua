-- C++ debugging with codelldb (from mason). Release builds step poorly; configure RelWithDebInfo or Debug first
local function dap(fn, ...)
  local args = { ... }
  return function() require("dap")[fn](unpack(args)) end
end

return {
  "mfussenegger/nvim-dap",
  dependencies = {
    { "rcarriga/nvim-dap-ui", dependencies = { "nvim-neotest/nvim-nio" } },
    { "theHamsta/nvim-dap-virtual-text", opts = {} },
  },
  keys = {
    { "<leader>dd", function() require("config.cmake").debug_target() end, desc = "Debug an executable" },
    { "<leader>db", dap("toggle_breakpoint"), desc = "Toggle breakpoint" },
    {
      "<leader>dB",
      function()
        vim.ui.input({ prompt = "Break when: " }, function(cond)
          if cond then require("dap").set_breakpoint(cond) end
        end)
      end,
      desc = "Conditional breakpoint",
    },
    { "<leader>dc", dap("continue"), desc = "Continue" },
    { "<leader>dC", dap("run_to_cursor"), desc = "Run to cursor" },
    { "<leader>dl", dap("run_last"), desc = "Debug last again" },
    { "<leader>dj", dap("down"), desc = "Down the stack" },
    { "<leader>dk", dap("up"), desc = "Up the stack" },
    { "<leader>dT", dap("terminate"), desc = "Stop debugging" },
    { "<F10>", dap("step_over"), desc = "Step over" },
    { "<F11>", dap("step_into"), desc = "Step into" },
    { "<F12>", dap("step_out"), desc = "Step out" },
    { "<leader>du", function() require("dapui").toggle() end, desc = "Toggle debug windows" },
    { "<leader>de", function() require("dapui").eval() end, mode = { "n", "x" }, desc = "Evaluate" },
  },
  config = function()
    local d, ui = require("dap"), require("dapui")
    d.adapters.codelldb = { type = "executable", command = vim.fn.stdpath("data") .. "/mason/bin/codelldb" }
    ui.setup()
    d.listeners.after.event_initialized.dapui = function() ui.open() end
    d.listeners.before.event_terminated.dapui = function() ui.close() end
    d.listeners.before.event_exited.dapui = function() ui.close() end
  end,
}
