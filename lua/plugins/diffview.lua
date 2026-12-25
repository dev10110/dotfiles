-- diffview: review a branch's changes against the remote default branch, like a GitLab MR
return {
  "dlyongemallo/diffview-plus.nvim", -- maintained fork of sindrets/diffview.nvim (needed by gitlab.nvim)
  cmd = { "DiffviewOpen", "DiffviewFileHistory" },
  config = function()
    -- GitLab-style colours: old side red, new side green, changed words darker
    vim.api.nvim_set_hl(0, "MrDiffDel", { bg = "#3f2326" })
    vim.api.nvim_set_hl(0, "MrDiffDelText", { bg = "#7a3134" })
    vim.api.nvim_set_hl(0, "MrDiffAdd", { bg = "#21382a" })
    vim.api.nvim_set_hl(0, "MrDiffAddText", { bg = "#33693f" })
    vim.api.nvim_set_hl(0, "MrDiffFiller", { fg = "#3a3a3a", bg = "#202020" })

    local diffopt
    require("diffview").setup({
      use_icons = false,
      enhanced_diff_hl = true,
      hooks = {
        view_enter = function()
          diffopt = vim.o.diffopt
          vim.opt.diffopt:remove("inline:char")
          vim.opt.diffopt:append("inline:word")
          require("config.mr_comments").attach()
        end,
        view_leave = function()
          vim.o.diffopt = diffopt
          require("config.mr_comments").detach()
        end,
        -- start in the new side of the diff so ]c/[c work straight away (<Tab>/<S-Tab> switch files)
        view_opened = function(view)
          vim.schedule(function()
            view.cur_layout:get_main_win():focus()
          end)
        end,
        diff_buf_win_enter = function(bufnr, winid, ctx)
          -- index buffers are writable and :w stages them; lock them so edits only land in the working tree
          if vim.bo[bufnr].buftype == "acwrite" and vim.api.nvim_buf_get_name(bufnr):match("^diffview://") then
            vim.bo[bufnr].modifiable = false
          end
          require("config.mr_comments").attach(bufnr)
          local side = ctx.symbol == "a" and "Del" or "Add"
          vim.wo[winid].fillchars = "diff:╱"
          vim.wo[winid].winhighlight = table.concat({
            "DiffAdd:MrDiff" .. side,
            "DiffChange:MrDiff" .. side,
            "DiffText:MrDiff" .. side .. "Text",
            "DiffTextAdd:MrDiff" .. side .. "Text",
            "DiffDelete:MrDiffFiller",
          }, ",")
        end,
      },
    })
  end,
  keys = {
    { "<leader>gv", "<Cmd>DiffviewOpen<CR>", desc = "Diff working tree (staged/unstaged split)" },
    { "<leader>gV", "<Cmd>DiffviewOpen HEAD<CR>", desc = "Diff working tree vs HEAD (combined)" },
    { "<leader>gm", "<Cmd>DiffviewOpen origin/HEAD...HEAD --imply-local<CR>", desc = "Diff MR against remote default branch" },
    { "<leader>gP", function() require("config.mr_comments").publish() end, desc = "Publish draft MR comments" },
    {
      "<leader>gc",
      "<Cmd>DiffviewFileHistory --range=origin/HEAD...HEAD --right-only --no-merges --reverse<CR>",
      desc = "Step through MR commits, oldest first",
    },
    { "<leader>gh", "<Cmd>DiffviewFileHistory %<CR>", desc = "Git history of current file" },
    { "<leader>gq", "<Cmd>DiffviewClose<CR>", desc = "Close diffview" },
  },
}
