-- gitlab.nvim: review GitLab MRs in nvim, leaving inline comments as drafts and publishing them as one review
-- stdout of cmd, trimmed; stderr is kept separate so glab notices can't leak into the token
local function run(cmd)
  local res = vim.system(cmd, { text = true }):wait()
  return res.code == 0 and vim.trim(res.stdout or "") or nil
end

-- token + url for whichever GitLab host the repo's origin points at, from glab's keyring
local function glab_auth()
  local fail = function(msg)
    vim.notify("gitlab.nvim: " .. msg, vim.log.levels.ERROR)
    return nil, nil, msg
  end
  local remote = run({ "git", "remote", "get-url", "origin" }) or ""
  local host = remote:match("^[%w+.-]+://[^@/]*@?([^/:]+)") or remote:match("^[^@]+@([^:]+):")
  if not host then
    return fail("could not read host from `origin` remote")
  end
  local token = run({ "glab", "config", "get", "token", "--host", host })
  if not token or not token:match("^[%w_.-]+$") then
    return fail("no usable glab token for " .. host .. " (run `glab auth login --hostname " .. host .. "`)")
  end
  return token, "https://" .. host, nil
end

return {
  "harrisoncramer/gitlab.nvim",
  -- later versions send old_line/new_line in line_range, which GitLab <= 17.8 rejects ("must be a valid json schema")
  version = "v4.1.1",
  dependencies = { "MunifTanjim/nui.nvim", "nvim-lua/plenary.nvim", "dlyongemallo/diffview-plus.nvim" },
  keys = {
    { "glS", function() require("gitlab").review() end, desc = "GitLab: review MR for current branch" },
    { "glc", function() require("gitlab").choose_merge_request() end, desc = "GitLab: choose MR to review" },
  },
  opts = {
    auth_provider = glab_auth,
    reviewer_settings = { diffview = { imply_local = true } }, -- new side is the real file, so LSP works
    discussion_tree = { draft_mode = true }, -- comments are drafts until glP
  },
}
