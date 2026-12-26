-- gitsigns: hunk navigation/staging, plus a movable diff base for reviewing a whole branch
local function git(args, cwd)
  return vim.system(vim.list_extend({ "git" }, args), { text = true, cwd = cwd }):wait()
end

local function base()
  return require("config.gitsigns_base")
end

-- Set the base to merge-base(HEAD, branch) so only this branch's own changes show up
local function base_at_fork_point(branch)
  local root = base().root()
  if not root then
    return vim.notify("gitsigns base: not in a git repository", vim.log.levels.ERROR)
  end
  branch = (branch and branch ~= "") and branch or "origin/HEAD"
  local out = git({ "merge-base", "HEAD", branch }, root)
  if out.code ~= 0 then
    return vim.notify("gitsigns base: " .. vim.trim(out.stderr), vim.log.levels.ERROR)
  end
  local sha = vim.trim(out.stdout)
  base().set(root, sha)
  vim.notify(("gitsigns base = %s (fork point from %s)"):format(sha:sub(1, 9), branch))
end

local function pick_any_branch(root)
  Snacks.picker.git_branches({
    cwd = root,
    all = true,
    title = "Gitsigns base: all branches",
    confirm = function(picker, item)
      picker:close()
      if item and item.branch then base_at_fork_point(item.branch) end
    end,
  })
end

-- Pick what this branch is stacked on: the default branch, or any branch between it and HEAD
local function pick_base()
  local root = base().root()
  if not root then
    return vim.notify("gitsigns base: not in a git repository", vim.log.levels.ERROR)
  end
  local fork = git({ "merge-base", "HEAD", "origin/HEAD" }, root)
  if fork.code ~= 0 then return pick_any_branch(root) end
  local sha = vim.trim(fork.stdout)

  local items = { { text = "origin/HEAD", branch = "origin/HEAD", sha = sha:sub(1, 9), note = "default branch" } }
  local log = git({
    "log", "--topo-order", "--format=%h%x09%D", "--decorate-refs=refs/heads", "--decorate-refs=refs/remotes",
    "--decorate-refs-exclude=refs/remotes/*/HEAD", sha .. "..HEAD~",
  }, root)
  for i, line in ipairs(vim.split(log.stdout or "", "\n", { trimempty = true })) do
    local commit, refs = line:match("^(%S+)\t(.*)$")
    for ref in (refs or ""):gmatch("[^, ]+") do
      items[#items + 1] = { text = ref, branch = ref, sha = commit, note = i .. " commits back" }
    end
  end

  Snacks.picker({
    title = "Gitsigns base (<C-a> all branches)",
    items = items,
    layout = { preset = "select" },
    format = function(item)
      return {
        { item.sha, "SnacksPickerGitCommit" }, { " " },
        { item.branch, "SnacksPickerGitBranch" }, { "  " .. item.note, "Comment" },
      }
    end,
    win = { input = { keys = { ["<C-a>"] = { "all_branches", mode = { "i", "n" } } } } },
    actions = {
      all_branches = function(picker)
        picker:close()
        vim.schedule(function() pick_any_branch(root) end)
      end,
    },
    confirm = function(picker, item)
      picker:close()
      if item then base_at_fork_point(item.branch) end
    end,
  })
end

return {
  "lewis6991/gitsigns.nvim",
  event = { "BufReadPre", "BufNewFile" },
  cmd = "Gitsigns",
  keys = {
    { "<leader>gB", pick_base, desc = "Pick gitsigns base (branch fork point)" },
    { "<leader>gb", function() base().reset_all() end, desc = "Reset gitsigns base" },
    { "<leader>gr", function() require("config.review").pick() end, desc = "Review branch commit by commit" },
    { "<leader>gR", function() require("config.review").finish() end, desc = "End commit review, back to branch" },
  },
  init = function()
    vim.api.nvim_create_user_command("GitsignsForkPoint", function(cmd)
      base_at_fork_point(cmd.args)
    end, { nargs = "?", desc = "Gitsigns base at merge-base with origin/HEAD (or given branch)" })
  end,
  opts = {
    on_attach = function(buf)
      local gs = require("gitsigns")
      base().on_attach(buf)
      local function map(mode, lhs, rhs, desc)
        vim.keymap.set(mode, lhs, rhs, { buffer = buf, desc = desc })
      end

      -- ]h/[h also work inside diffview/diff mode
      map("n", "]h", function()
        if vim.wo.diff then return vim.cmd.normal({ "]czz", bang = true }) end
        gs.nav_hunk("next", nil, function() vim.schedule(function() vim.cmd.normal({ "zz", bang = true }) end) end)
      end, "Next hunk")
      map("n", "[h", function()
        if vim.wo.diff then return vim.cmd.normal({ "[czz", bang = true }) end
        gs.nav_hunk("prev", nil, function() vim.schedule(function() vim.cmd.normal({ "zz", bang = true }) end) end)
      end, "Prev hunk")
      map("n", "]H", function() gs.nav_hunk("last") end, "Last hunk")
      map("n", "[H", function() gs.nav_hunk("first") end, "First hunk")

      map({ "n", "x" }, "<leader>hs", ":Gitsigns stage_hunk<CR>", "Stage/unstage hunk")
      map({ "n", "x" }, "<leader>hr", ":Gitsigns reset_hunk<CR>", "Reset hunk")
      map("n", "<leader>hS", gs.stage_buffer, "Stage buffer")
      map("n", "<leader>hR", gs.reset_buffer, "Reset buffer")
      map("n", "<leader>hp", gs.preview_hunk_inline, "Preview hunk inline")
      map("n", "<leader>hb", function() gs.blame_line({ full = true }) end, "Blame line")
      map("n", "<leader>hB", gs.blame, "Blame buffer")
      map("n", "<leader>hd", gs.diffthis, "Diff against base")
      map("n", "<leader>hw", function()
        gs.toggle_linehl()
        gs.toggle_word_diff()
      end, "Toggle line/word highlight")
      map({ "o", "x" }, "ih", ":<C-U>Gitsigns select_hunk<CR>", "Select hunk")
    end,
  },
}
