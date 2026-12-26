return {
  -- diagnostics next to the code
  {
    "rachartier/tiny-inline-diagnostic.nvim",
    event = "VeryLazy",
    priority = 1000,
    config = function()
      require("tiny-inline-diagnostic").setup({ options = { multilines = { enabled = true, always_show = true } } })
      vim.diagnostic.config({ virtual_text = false })
    end,
  },
  -- LSP progress, e.g. clangd indexing
  { "j-hui/fidget.nvim", event = "LspAttach", opts = {} },
}
