-- Review a branch one commit at a time: check out each commit with gitsigns diffing against its parent
local M = {}
local base = require("config.gitsigns_base")

---@type table<string, string> repo root -> branch under review
local reviewing = {}

local function git(args, cwd)
  local res = vim.system(vim.list_extend({ "git" }, args), { text = true, cwd = cwd }):wait()
  return res.code == 0 and vim.trim(res.stdout) or nil, vim.trim(res.stderr or "")
end

local function notify(msg, level)
  vim.notify(msg, level or vim.log.levels.INFO, { title = "Git review" })
end

local function current_branch(root)
  return (git({ "symbolic-ref", "--quiet", "--short", "HEAD" }, root))
end

-- Go back to the branch under review and drop the per-commit base
function M.finish(root)
  root = root or base.root()
  local branch = root and reviewing[root]
  if not branch then
    return notify("No branch review in progress", vim.log.levels.WARN)
  end
  if current_branch(root) ~= branch then
    local ok, err = git({ "switch", branch }, root)
    if not ok then
      return notify("Could not return to " .. branch .. ":\n" .. err, vim.log.levels.ERROR)
    end
  end
  reviewing[root] = nil
  base.set(root, nil)
  vim.cmd.checktime()
  notify("Back on " .. branch)
end

local function checkout(root, branch, commit)
  local ok, err = git({ "checkout", "--detach", commit }, root)
  if not ok then
    return notify("Could not check out " .. commit .. ":\n" .. err, vim.log.levels.ERROR)
  end
  reviewing[root] = branch
  local parent = git({ "rev-parse", "--verify", "--quiet", commit .. "^" }, root)
  base.set(root, parent)
  vim.cmd.checktime()
  notify(("At %s of %s (<leader>gR to go back)"):format(commit, branch))
end

-- Pick a commit of the branch to check out; while reviewing, the cursor starts on the current commit
function M.pick()
  local root = base.root()
  if not root then
    return notify("Not in a git repository", vim.log.levels.WARN)
  end
  local on_branch = current_branch(root)
  local branch = on_branch or reviewing[root]
  if not branch then
    return notify("Check out the branch to review first", vim.log.levels.WARN)
  end

  local head = not on_branch and git({ "rev-parse", "HEAD" }, root)
  local fork = git({ "merge-base", branch, "origin/HEAD" }, root)
  local range = (fork and fork ~= git({ "rev-parse", branch }, root)) and (fork .. ".." .. branch) or branch
  local positioned, picker = false, nil
  picker = Snacks.picker.git_log({
    cwd = root,
    title = "Review " .. branch,
    cmd_args = { "--pretty=format:%h%d %s (%ch) <%an>", range },
    matcher = {
      on_done = function()
        if positioned or not head or not picker or picker.closed then return end
        positioned = true
        for i = 1, picker.list:count() do
          local item = picker.list:get(i)
          if item and vim.startswith(head, item.commit) then return picker.list:view(i) end
        end
      end,
    },
    confirm = function(p, item)
      p:close()
      if item then checkout(root, branch, item.commit) end
    end,
  })
end

vim.api.nvim_create_autocmd("VimLeavePre", {
  group = vim.api.nvim_create_augroup("branch_review", { clear = true }),
  callback = function()
    if #vim.api.nvim_list_uis() == 0 then return end
    for root, branch in pairs(reviewing) do
      if current_branch(root) ~= branch
        and vim.fn.confirm("Return to " .. branch .. " before exiting?", "&Yes\n&No", 1) == 1 then
        local ok, err = git({ "switch", branch }, root)
        if not ok then vim.fn.confirm("Could not return to " .. branch .. ":\n" .. err, "&OK") end
      end
    end
  end,
})

return M
