-- Gitsigns bases per repository. `change_base(rev, true)` applies one revision
-- to every buffer, which breaks buffers from other repos (e.g. a submodule and
-- its superproject). Instead keep a base per repo toplevel and apply it only
-- to buffers belonging to that repo, including ones attached later.
local M = {}

---@type table<string, string>
local bases = {}

local function buf_root(buf)
  local status = vim.b[buf].gitsigns_status_dict
  return status and status.root or nil
end

local function apply(buf, base)
  vim.api.nvim_buf_call(buf, function()
    require("gitsigns").change_base(base, false)
  end)
end

--- Git toplevel for a buffer (defaults to current), or nil.
function M.root(buf)
  buf = buf or 0
  local root = buf_root(buf)
  if root then
    return root
  end
  local file = vim.api.nvim_buf_get_name(buf)
  local dir = file ~= "" and vim.fs.dirname(file) or vim.fn.getcwd()
  if not vim.uv.fs_stat(dir) then
    dir = vim.fn.getcwd()
  end
  local result = vim.system({ "git", "rev-parse", "--show-toplevel" }, { cwd = dir, text = true }):wait()
  return result.code == 0 and vim.trim(result.stdout) or nil
end

--- Base for a repo root (nil = index, gitsigns default).
function M.get(root)
  return root and bases[root] or nil
end

--- Set (or clear with nil) the base for one repo and update its buffers.
function M.set(root, base)
  if not root then
    return
  end
  bases[root] = base
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and buf_root(buf) == root then
      apply(buf, base)
    end
  end
end

--- Clear the bases of every repo.
function M.reset_all()
  bases = {}
  require("gitsigns").change_base(nil, true)
end

--- Call from gitsigns on_attach. The buffer cache is created right after
--- on_attach returns and the first update then loads the comparison text
--- asynchronously. Changing the base before that text is loaded races with
--- it: the stale text gets stored after our invalidation and the follow-up
--- update reuses it. So wait until the initial text is loaded, then apply.
function M.on_attach(buf)
  local base = M.get(buf_root(buf))
  if not base then
    return
  end

  local cache = require("gitsigns.cache").cache
  local timer = assert(vim.uv.new_timer())
  local tries, done = 0, false
  local function stop()
    done = true
    if not timer:is_closing() then
      timer:close()
    end
  end
  timer:start(0, 50, vim.schedule_wrap(function()
    if done then
      return
    end
    tries = tries + 1
    local bcache = vim.api.nvim_buf_is_valid(buf) and cache[buf] or nil
    -- Give up if detached, or after ~30s (e.g. buffer never shown).
    if (tries > 1 and not bcache) or tries > 600 then
      stop()
      return
    end
    if bcache and bcache.compare_text then
      stop()
      if bcache.git_obj.revision ~= base then
        apply(buf, base)
      end
    end
  end))
end

return M
