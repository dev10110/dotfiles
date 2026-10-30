-- gitsigns: hunk navigation/staging, plus a movable diff base for reviewing a whole branch
local function git(args, cwd)
  return vim.system(vim.list_extend({ "git" }, args), { text = true, cwd = cwd }):wait()
end

-- Set the base to merge-base(HEAD, branch) so only this branch's own changes show up
local function base_at_fork_point(branch)
  local cwd = vim.fn.expand("%:p:h")
  cwd = vim.fn.isdirectory(cwd) == 1 and cwd or vim.uv.cwd()
  branch = (branch and branch ~= "") and branch or "origin/HEAD"
  local out = git({ "merge-base", "HEAD", branch }, cwd)
  if out.code ~= 0 then
    vim.notify("gitsigns base: " .. vim.trim(out.stderr), vim.log.levels.ERROR)
    return
  end
  local sha = vim.trim(out.stdout)
  require("gitsigns").change_base(sha, true)
  vim.notify(("gitsigns base = %s (fork point from %s)"):format(sha:sub(1, 9), branch))
end

return {
  "lewis6991/gitsigns.nvim",
  event = { "BufReadPre", "BufNewFile" },
  cmd = "Gitsigns",
  keys = {
    { "<leader>gB", function() base_at_fork_point() end, desc = "Gitsigns base at branch fork point" },
    { "<leader>gb", "<Cmd>Gitsigns reset_base true<CR>", desc = "Reset gitsigns base" },
  },
  init = function()
    vim.api.nvim_create_user_command("GitsignsForkPoint", function(cmd)
      base_at_fork_point(cmd.args)
    end, { nargs = "?", desc = "Gitsigns base at merge-base with origin/HEAD (or given branch)" })
  end,
  opts = {
    on_attach = function(buf)
      local gs = require("gitsigns")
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
