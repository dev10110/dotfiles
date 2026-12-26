-- Show a task's live output in a small window at the bottom, without taking focus.
-- It closes when the task ends, unless it failed with nothing in the quickfix list to explain why.
local HEIGHT = 8
local win

local function close()
  if win and vim.api.nvim_win_is_valid(win) then pcall(vim.api.nvim_win_close, win, true) end
  win = nil
end

return {
  desc = "Show live output in a small bottom window",
  constructor = function()
    return {
      on_start = function(_, task)
        close()
        local buf = task:get_bufnr()
        if not buf then return end
        win = vim.api.nvim_open_win(buf, false, { split = "below", win = -1, height = HEIGHT })
        for opt, value in pairs({ winfixheight = true, number = false, relativenumber = false, signcolumn = "no" }) do
          vim.wo[win][0][opt] = value
        end
      end,
      on_complete = function(_, _, status)
        local explained = vim.iter(vim.fn.getqflist()):any(function(item) return item.valid == 1 end)
        vim.schedule(status == "FAILURE" and not explained and vim.cmd.cclose or close)
      end,
    }
  end,
}
