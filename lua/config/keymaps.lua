-- diagnostics by severity (]d/[d are built in)
for key, severity in pairs({ e = "ERROR", w = "WARN" }) do
  for prefix, count in pairs({ ["]"] = 1, ["["] = -1 }) do
    vim.keymap.set("n", prefix .. key, function()
      vim.diagnostic.jump({ count = count, severity = vim.diagnostic.severity[severity] })
    end, { desc = (count == 1 and "Next " or "Prev ") .. (key == "e" and "error" or "warning") })
  end
end

-- quickfix, wrapping at the ends
vim.keymap.set("n", "]q", "<Cmd>try | cnext | catch | silent! cfirst | endtry<CR>", { desc = "Next quickfix" })
vim.keymap.set("n", "[q", "<Cmd>try | cprevious | catch | silent! clast | endtry<CR>", { desc = "Prev quickfix" })

-- keep the cursor centred when jumping
vim.keymap.set("n", "<C-d>", "<C-d>zz")
vim.keymap.set("n", "<C-u>", "<C-u>zz")
vim.keymap.set("n", "n", "nzzzv")
vim.keymap.set("n", "N", "Nzzzv")

vim.api.nvim_create_autocmd("TextYankPost", {
  group = vim.api.nvim_create_augroup("highlight_yank", { clear = true }),
  callback = function() vim.hl.on_yank() end,
})

-- Remove lines first..last from the quickfix (or location) list in the current window
local function delete_entries(first, last)
  local is_loc = vim.fn.getwininfo(vim.api.nvim_get_current_win())[1].loclist == 1
  local items = is_loc and vim.fn.getloclist(0) or vim.fn.getqflist()
  for _ = first, math.min(last, #items) do
    table.remove(items, first)
  end
  if is_loc then
    vim.fn.setloclist(0, {}, "r", { items = items })
  else
    vim.fn.setqflist({}, "r", { items = items })
  end
  vim.fn.cursor(math.min(first, math.max(#items, 1)), 1)
end

vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("quickfix_keys", { clear = true }),
  pattern = "qf",
  callback = function(ev)
    vim.keymap.set("n", "dd", function()
      local line = vim.fn.line(".")
      delete_entries(line, line + vim.v.count1 - 1)
    end, { buffer = ev.buf, desc = "Delete entry" })
    vim.keymap.set("x", "d", function()
      local a, b = vim.fn.line("v"), vim.fn.line(".")
      vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx", false)
      delete_entries(math.min(a, b), math.max(a, b))
    end, { buffer = ev.buf, desc = "Delete entries" })
    vim.keymap.set("n", "<Esc>", "<Cmd>close<CR>", { buffer = ev.buf, desc = "Close" })
  end,
})
