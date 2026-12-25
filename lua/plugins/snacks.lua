-- snacks.nvim picker: fuzzy finding, LSP navigation and git review pickers (replaces telescope)
-- Git pickers diff against the gitsigns base, so <leader>gB (fork point) scopes them to the branch.
local function gitsigns_base()
  local base = require("config.gitsigns_base")
  return base.get(base.root())
end

-- Live-search the text of every hunk in the current diff, then jump to the match
local function git_diff_search()
  local opts = { base = gitsigns_base(), group = false }
  Snacks.picker({
    title = "Git Diff Search",
    preview = "diff",
    confirm = "jump",
    matcher = { sort_empty = true },
    format = function(item, picker)
      local ret = require("snacks.picker.format").git_status(item, picker)
      if item.line and item.line ~= "" then
        ret[#ret + 1] = { " " }
        Snacks.picker.highlight.format(item, item.line, ret)
      end
      return ret
    end,
    finder = function(_, ctx)
      local finder = require("snacks.picker.source.git").diff(opts, ctx)
      return function(cb)
        finder(function(item)
          local text = vim.trim(item.diff:gsub("%s+", " "))
          item.text = text
          item.line = vim.fn.strcharpart(text, 0, 200)
          cb(item)
        end)
      end
    end,
  })
end

return {
  "folke/snacks.nvim",
  priority = 1000,
  lazy = false,
  opts = {
    bigfile = { enabled = true, notify = false },
    picker = {
      sources = {
        files = { exclude = { ".cache" } },
        grep = { exclude = { ".cache" } },
        git_log = {
          cmd_args = { "--pretty=format:%h%d %s (%ch) <%an>" },
          win = {
            input = {
              keys = {
                ["D"] = { "diffview", mode = { "n" } },
                ["<C-d>"] = { "diffview_commit", mode = { "i", "n" } },
                ["B"] = { "gitsigns_base", mode = { "n" } },
              },
            },
          },
          actions = {
            -- Diff the working tree against the selected commit
            diffview = function(picker, item)
              picker:close()
              vim.schedule(function() vim.cmd("DiffviewOpen " .. item.commit) end)
            end,
            -- Show only what the selected commit changed
            diffview_commit = function(picker, item)
              picker:close()
              vim.schedule(function() vim.cmd(("DiffviewOpen %s~..%s"):format(item.commit, item.commit)) end)
            end,
            -- Make gitsigns (and the git pickers) diff against the selected commit
            gitsigns_base = function(picker, item)
              picker:close()
              require("config.gitsigns_base").set(item.cwd, item.commit)
              vim.notify("gitsigns base = " .. item.commit)
            end,
          },
        },
      },
    },
  },
  keys = {
    -- files / search
    { "<leader><leader>", function() Snacks.picker.smart({ filter = { cwd = true } }) end, desc = "Find files" },
    { "<leader>/", function() Snacks.picker.grep() end, desc = "Live grep" },
    { "<leader>/", function() Snacks.picker.grep_word() end, mode = "x", desc = "Grep selection" },
    { "<leader>,", function() Snacks.picker.buffers() end, desc = "Buffers" },
    { "<leader>fr", function() Snacks.picker.recent({ filter = { cwd = true } }) end, desc = "Recent files" },
    { "<leader>sb", function() Snacks.picker.lines() end, desc = "Buffer lines" },
    { "<leader>sh", function() Snacks.picker.help() end, desc = "Help pages" },
    { "<leader>sk", function() Snacks.picker.keymaps() end, desc = "Keymaps" },
    { "<leader>sq", function() Snacks.picker.qflist() end, desc = "Quickfix list" },
    { "<leader>sd", function() Snacks.picker.diagnostics() end, desc = "Diagnostics" },
    { "<leader>ss", function() Snacks.picker.lsp_symbols() end, desc = "LSP symbols" },
    { "<leader>sS", function() Snacks.picker.lsp_workspace_symbols() end, desc = "LSP workspace symbols" },
    { "<leader>sR", function() Snacks.picker.resume() end, desc = "Resume last picker" },
    -- git
    { "<leader>gs", function() Snacks.picker.git_status() end, desc = "Git status" },
    { "<leader>gl", function() Snacks.picker.git_log() end, desc = "Git log (D diffview, <C-d> commit, B base)" },
    { "<leader>gL", function() Snacks.picker.git_log_line() end, desc = "Git log of current line" },
    { "<leader>gd", function() Snacks.picker.git_diff({ base = gitsigns_base(), group = true }) end, desc = "Changed files vs gitsigns base" },
    { "<leader>gD", function() Snacks.picker.git_diff({ base = gitsigns_base() }) end, desc = "Hunks vs gitsigns base" },
    { "<leader>gS", git_diff_search, desc = "Search diff text" },
  },
}
