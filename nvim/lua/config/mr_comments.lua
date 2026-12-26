-- draft comments on the branch's GitLab MR from the <leader>gm diff; GitLab is only contacted when commenting
-- cc / visual c: write a comment (:w saves it as a draft, :q! discards), <leader>gP: publish all drafts
local M = {}

local MR_RANGE = "origin/HEAD...HEAD" -- what <leader>gm opens
local ns = vim.api.nvim_create_namespace("mr_comments")
local attached = {} ---@type table<integer, true>
local pending = 0 -- requests in flight

local function notify(msg, level)
  vim.notify("MR comments: " .. msg, level or vim.log.levels.INFO)
end

local function git(root, ...)
  local res = vim.system({ "git", "-C", root, ... }, { text = true }):wait()
  return res.code == 0 and vim.trim(res.stdout) or nil
end

-- calls cb(data, err) with the decoded response
local function api(root, method, endpoint, body, cb)
  local cmd = { "glab", "api", "-X", method, endpoint }
  if body then
    vim.list_extend(cmd, { "-H", "Content-Type: application/json", "--input", "-" })
  end
  pending = pending + 1
  local opts = { cwd = root, text = true, timeout = 20000, stdin = body and vim.json.encode(body) or nil }
  vim.system(cmd, opts, vim.schedule_wrap(function(res)
    pending = pending - 1
    if res.code ~= 0 then
      local msg = vim.trim(res.stderr or "") ~= "" and res.stderr or res.stdout
      return cb(nil, vim.trim(msg or "") ~= "" and vim.trim(msg) or "GitLab request failed or timed out")
    end
    local ok, data = pcall(vim.json.decode, res.stdout, { luanil = { object = true } })
    cb(ok and data or {}, nil)
  end))
end

-- the open MR whose head is the local HEAD, so local line numbers are the ones GitLab has
local function find_mr(root, cb)
  local branch, head = git(root, "branch", "--show-current"), git(root, "rev-parse", "HEAD")
  if not branch or branch == "" then
    return cb(nil, "not on a branch")
  end
  local query = "projects/:id/merge_requests?state=opened&source_branch=" .. vim.uri_encode(branch, "rfc3986")
  api(root, "GET", query, nil, function(mrs, err)
    if err then
      return cb(nil, err)
    end
    if not mrs[1] then
      return cb(nil, "no open MR for " .. branch)
    end
    for _, mr in ipairs(mrs) do
      if mr.sha == head then
        return api(root, "GET", "projects/:id/merge_requests/" .. mr.iid, nil, cb)
      end
    end
    cb(nil, ("HEAD differs from !%d on GitLab, push or pull first"):format(mrs[1].iid))
  end)
end

-- hunks of a `git diff -U0`, as the first line and line count on each side
function M.parse_hunks(diff)
  local hunks = {}
  for a, b, c, d in ("\n" .. diff):gmatch("\n@@ %-(%d+),?(%d*) %+(%d+),?(%d*) @@") do
    local h = { old = tonumber(a), old_n = tonumber(b) or 1, new = tonumber(c), new_n = tonumber(d) or 1 }
    -- an empty side names the line before the hunk; GitLab keeps 0 when the whole file is added or deleted
    h.old = h.old_n == 0 and not diff:find("\n--- /dev/null\n", 1, true) and h.old + 1 or h.old
    h.new = h.new_n == 0 and not diff:find("\n+++ /dev/null\n", 1, true) and h.new + 1 or h.new
    hunks[#hunks + 1] = h
  end
  return hunks
end

-- GitLab's old/new line pair for a line on one side ("old" or "new"), and whether it was added, removed or neither
function M.locate(hunks, side, line)
  local other = side == "new" and "old" or "new"
  local shift = 0
  for _, h in ipairs(hunks) do
    if line < h[side] then
      break
    end
    if line < h[side] + h[side .. "_n"] then
      -- GitLab lists removed lines first, so added ones follow the hunk's whole old side
      local at = side == "new" and h.old + h.old_n or h.new
      return { [side] = line, [other] = at, change = side == "new" and "added" or "removed" }
    end
    shift = h[other] + h[other .. "_n"] - h[side] - h[side .. "_n"]
  end
  return { [side] = line, [other] = line + shift }
end

function M.position(refs, target, hunks)
  local first, last = M.locate(hunks, target.side, target.first), M.locate(hunks, target.side, target.last)
  local pos = {
    position_type = "text",
    base_sha = refs.base_sha,
    start_sha = refs.start_sha,
    head_sha = refs.head_sha,
    old_path = target.old_path,
    new_path = target.new_path,
    old_line = last.change ~= "added" and last.old or nil,
    new_line = last.change ~= "removed" and last.new or nil,
  }
  if target.first ~= target.last then
    local function point(l)
      return {
        line_code = ("%s_%d_%d"):format(M.sha1(target.new_path), l.old, l.new),
        type = l.change == "added" and "new" or "old",
      }
    end
    pos.line_range = { start = point(first), ["end"] = point(last) }
  end
  return pos
end

-- vim only has sha256()
function M.sha1(text)
  return vim.trim(vim.system({ "sha1sum" }, { stdin = text, text = true }):wait().stdout):match("^%x+")
end

-- what the cursor or selection points at, or nil and why it can't be commented on
local function get_target(first, last)
  local view = require("diffview.lib").get_current_view()
  local entry, layout = view and view.cur_entry, view and view.cur_layout
  local win = vim.api.nvim_get_current_win()
  local side = layout and (win == layout.a.id and "old" or win == layout.b.id and "new")
  if not entry or not side or vim.api.nvim_buf_get_name(0):match("^diffview://null") then
    return nil, "no file on this side of the diff"
  end
  local target = {
    root = view.adapter.ctx.toplevel,
    buf = vim.api.nvim_get_current_buf(),
    side = side,
    first = math.min(first, last),
    last = math.max(first, last),
    new_path = entry.path,
    old_path = entry.oldpath or entry.path,
    left = view.left.commit,
  }
  if side == "new" and (vim.bo.modified or not git(target.root, "diff", "--quiet", "HEAD", "--", entry.path)) then
    return nil, "this file has uncommitted changes, so its lines may not match GitLab"
  end
  return target
end

local function post(target, mr, text, cb)
  local refs, root = mr.diff_refs, target.root
  if target.side == "old" then
    local shown = git(root, "rev-parse", target.left .. ":" .. target.old_path)
    if not shown or shown ~= git(root, "rev-parse", refs.base_sha .. ":" .. target.old_path) then
      return cb(("the old side differs from the base of !%d (targets %s)"):format(mr.iid, mr.target_branch))
    end
  end
  local diff = git(root, "diff", "-U0", "-M", "--no-color", "--no-ext-diff", refs.base_sha, refs.head_sha, "--", target.old_path, target.new_path)
  local hunks = M.parse_hunks(diff or "")
  if #hunks == 0 then
    return cb(("!%d has no line changes in this file"):format(mr.iid))
  end
  local body = { note = text, position = M.position(refs, target, hunks) }
  api(root, "POST", ("projects/:id/merge_requests/%d/draft_notes"):format(mr.iid), body, function(_, err)
    cb(err)
  end)
end

function M.comment(first, last)
  local target, why = get_target(first, last)
  if not target then
    return notify(why, vim.log.levels.WARN)
  end
  local where = target.new_path .. ":" .. target.first .. (target.last > target.first and "-" .. target.last or "")

  local save
  local function open(lines)
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_name(buf, ("mr-comment://%d/%s"):format(buf, where))
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines or {})
    vim.bo[buf].buftype = "acwrite"
    vim.bo[buf].bufhidden = "wipe" -- also makes :q refuse to drop unsaved text
    vim.bo[buf].filetype = "markdown"
    vim.bo[buf].modified = lines ~= nil
    vim.api.nvim_create_autocmd("BufWriteCmd", { buffer = buf, callback = function() save(buf) end })
    local width = math.min(90, vim.o.columns - 4)
    local win = vim.api.nvim_open_win(buf, true, {
      relative = "editor",
      row = math.floor((vim.o.lines - 10) / 2),
      col = math.floor((vim.o.columns - width) / 2),
      width = width,
      height = 10,
      border = "rounded",
      title = " " .. where .. " ",
      footer = " :w save draft, :q! discard ",
    })
    vim.wo[win].wrap = true
  end

  -- look the MR up while the comment is being written, so problems show early and saving is quick
  local found, on_found
  local function lookup()
    found = nil
    find_mr(target.root, function(mr, err)
      found = { mr = mr, err = err }
      if on_found then
        on_found()
      elseif err then
        notify(err, vim.log.levels.WARN)
      end
    end)
  end

  function save(buf)
    local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
    local text = vim.trim(table.concat(lines, "\n"))
    if text == "" then
      return notify("nothing written, :q! to discard", vim.log.levels.WARN)
    end
    vim.bo[buf].modified = false
    vim.cmd.stopinsert()
    -- after the command ends, so :wq closes the popup and not the window under it
    vim.schedule(function()
      if vim.api.nvim_buf_is_valid(buf) then
        vim.api.nvim_buf_delete(buf, { force = true })
      end
    end)
    local function finish(err)
      if err then
        notify("not saved: " .. err, vim.log.levels.ERROR)
        return open(lines) -- keep what was written
      end
      notify(("draft saved on !%d, %s"):format(found.mr.iid, where))
      if vim.api.nvim_buf_is_valid(target.buf) then
        pcall(vim.api.nvim_buf_set_extmark, target.buf, ns, target.last - 1, 0, { virt_text = { { " [draft comment]", "DiagnosticInfo" } } })
      end
    end
    on_found = function()
      on_found = nil
      if found.err then
        return finish(found.err)
      end
      post(target, found.mr, text, finish)
    end
    if found and found.mr then
      on_found()
    elseif found then
      lookup()
    end
  end

  open()
  lookup()
  vim.cmd.startinsert()
end

function M.publish()
  local root = git(vim.fn.getcwd(), "rev-parse", "--show-toplevel")
  if not root then
    return notify("not in a git repository", vim.log.levels.WARN)
  end
  local function fail(err)
    notify(err, vim.log.levels.ERROR)
  end
  find_mr(root, function(mr, err)
    if err then
      return fail(err)
    end
    local drafts = ("projects/:id/merge_requests/%d/draft_notes"):format(mr.iid)
    api(root, "GET", drafts .. "?per_page=100", nil, function(notes, list_err)
      if list_err then
        return fail(list_err)
      end
      if #notes == 0 then
        return notify(("no drafts on !%d"):format(mr.iid))
      end
      local question = ("Publish %d draft comment(s) on !%d %s?"):format(#notes, mr.iid, mr.title)
      if vim.fn.confirm(question, "&Publish\n&Cancel", 2) ~= 1 then
        return
      end
      api(root, "POST", drafts .. "/bulk_publish", nil, function(_, publish_err)
        if publish_err then
          return fail(publish_err)
        end
        for _, buf in ipairs(vim.api.nvim_list_bufs()) do
          vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
        end
        notify(("published %d comment(s) on !%d"):format(#notes, mr.iid))
      end)
    end)
  end)
end

-- the new side is the real file, so the maps only exist while the MR diff is the current tab
function M.attach(bufnr)
  local view = require("diffview.lib").get_current_view()
  if not view or view.rev_arg ~= MR_RANGE then
    return
  end
  local bufs = { bufnr }
  if not bufnr and view.cur_layout then
    for _, side in ipairs({ view.cur_layout.a, view.cur_layout.b }) do
      if side and side.id and vim.api.nvim_win_is_valid(side.id) then
        bufs[#bufs + 1] = vim.api.nvim_win_get_buf(side.id)
      end
    end
  end
  for _, buf in ipairs(bufs) do
    attached[buf] = true
    vim.keymap.set("n", "cc", function()
      local line = vim.fn.line(".")
      M.comment(line, line + vim.v.count1 - 1)
    end, { buffer = buf, desc = "Comment on MR line" })
    vim.keymap.set("x", "c", function()
      local first, last = vim.fn.line("v"), vim.fn.line(".")
      vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx", false)
      M.comment(first, last)
    end, { buffer = buf, desc = "Comment on MR lines" })
  end
end

function M.detach()
  for buf in pairs(attached) do
    pcall(vim.keymap.del, "n", "cc", { buffer = buf })
    pcall(vim.keymap.del, "x", "c", { buffer = buf })
  end
  attached = {}
end

-- let a comment that was just saved reach GitLab before nvim exits
vim.api.nvim_create_autocmd("VimLeavePre", {
  callback = function()
    vim.wait(5000, function() return pending == 0 end, 20)
  end,
})

return M
