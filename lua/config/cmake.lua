-- Build, run and debug targets of the CMake + Ninja tree in build/, whatever it was last configured with
local M = {}
local JOBS = 4 -- unlimited jobs run this machine out of memory

-- Project root: the cwd, or else the nearest parent of the current file, with a configured build/
local function project_root()
  local cwd = vim.fn.getcwd()
  if vim.uv.fs_stat(cwd .. "/build/CMakeCache.txt") then return cwd end
  local root = vim.fs.root(0, "build/CMakeCache.txt")
  if not root then vim.notify("No configured build/ folder found", vim.log.levels.ERROR) end
  return root
end

local function build_task(root, target)
  local cmd = { "cmake", "--build", "build" }
  if target then vim.list_extend(cmd, { "--target", target }) end
  vim.list_extend(cmd, { "--", "-j" .. JOBS })
  return {
    name = "Build " .. (target or "all"),
    cmd = cmd,
    cwd = root,
    components = {
      "default",
      "unique",
      "build_window",
      {
        "on_output_quickfix",
        open_on_exit = "failure",
        close = true,
        items_only = true,
        relative_file_root = root .. "/build",
      },
    },
  }
end

-- Pick a linked target (executables only if asked) and call cb({ target, path })
local function pick_target(root, executables, prompt, cb)
  local res = vim.system({ "ninja", "-C", "build", "-t", "targets", "all" }, { cwd = root, text = true }):wait()
  if res.code ~= 0 then
    return vim.notify("Could not list targets:\n" .. res.stderr, vim.log.levels.ERROR)
  end
  local items = {}
  for path, kind, target in res.stdout:gmatch("([^\n]+): %u+_(%u+)_%u*_?LINKER__([^\n]+)_%w+") do
    if kind == "EXECUTABLE" or not executables then
      items[#items + 1] = { target = target, path = root .. "/build/" .. path }
    end
  end
  table.sort(items, function(a, b) return a.target < b.target end)
  vim.ui.select(items, { prompt = prompt, format_item = function(i) return i.target end }, function(item)
    if item then cb(item) end
  end)
end

local function with_args(cb)
  vim.ui.input({ prompt = "Arguments: " }, function(args)
    if args then cb(vim.fn.split(args)) end
  end)
end

function M.build()
  local root = project_root()
  if root then require("overseer").new_task(build_task(root)):start() end
end

function M.build_target()
  local root = project_root()
  if not root then return end
  pick_target(root, false, "Build target", function(item)
    require("overseer").new_task(build_task(root, item.target)):start()
  end)
end

-- Build an executable, then run it if that worked
function M.run_target()
  local root = project_root()
  if not root then return end
  pick_target(root, true, "Build and run", function(item)
    with_args(function(args)
      require("overseer").new_task({
        name = "Run " .. item.target,
        cmd = vim.list_extend({ item.path }, args),
        cwd = root,
        components = { { "dependencies", tasks = { build_task(root, item.target) } }, "default", "unique" },
      }):start()
    end)
  end)
end

function M.debug_target()
  local root = project_root()
  if not root then return end
  pick_target(root, true, "Debug (as last built)", function(item)
    if not vim.uv.fs_stat(item.path) then
      return vim.notify(item.target .. " isn't built yet", vim.log.levels.ERROR)
    end
    with_args(function(args)
      require("dap").run({
        type = "codelldb", request = "launch", name = item.target, program = item.path, args = args, cwd = root,
      })
    end)
  end)
end

-- Status line text for the running build, e.g. "Build all 123/4567"
function M.progress()
  if not package.loaded.overseer then return "" end -- don't load it just for the status line
  for _, task in ipairs(require("overseer").list_tasks({ status = "RUNNING", include_ephemeral = true })) do
    local buf = task:get_bufnr()
    if vim.startswith(task.name, "Build ") and buf and vim.api.nvim_buf_is_valid(buf) then
      local output = table.concat(vim.api.nvim_buf_get_lines(buf, -100, -1, false), "\n")
      return task.name .. " " .. (output:match(".*%[(%d+/%d+)%]") or "...")
    end
  end
  return ""
end

-- Run an overseer action on the most recent task
function M.last_task(action)
  local overseer = require("overseer")
  local task = overseer.list_tasks({ sort = require("overseer.task_list").sort_newest_first })[1]
  if not task then return vim.notify("No tasks yet") end
  overseer.run_action(task, action)
end

return M
