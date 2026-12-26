-- background CMake builds and runs; failures open in the quickfix list
local function cmake(fn, ...)
  local args = { ... }
  return function() require("config.cmake")[fn](unpack(args)) end
end

return {
  "stevearc/overseer.nvim",
  cmd = { "OverseerRun", "OverseerToggle", "OverseerShell" },
  keys = {
    { "<leader>b", cmake("build"), desc = "Build everything in build/" },
    { "<leader>ob", cmake("build_target"), desc = "Build a target" },
    { "<leader>oe", cmake("run_target"), desc = "Build and run an executable" },
    { "<leader>or", cmake("last_task", "restart"), desc = "Restart last task" },
    { "<leader>oc", cmake("last_task", "stop"), desc = "Stop last task" },
    { "<leader>of", cmake("last_task", "open float"), desc = "Output of last task" },
    { "<leader>ot", "<Cmd>OverseerToggle<CR>", desc = "Task list" },
  },
  opts = { task_list = { direction = "bottom" } },
}
