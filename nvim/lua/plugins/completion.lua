-- completion menu with signature help; Enter accepts, <C-n>/<C-p> move, <C-Space> opens it
return {
  "saghen/blink.cmp",
  version = "1.*", -- release tags ship prebuilt binaries
  dependencies = { "rafamadriz/friendly-snippets" },
  opts = {
    keymap = {
      preset = "enter",
      ["<C-u>"] = { "scroll_documentation_up", "fallback" },
      ["<C-d>"] = { "scroll_documentation_down", "fallback" },
    },
    signature = { enabled = true },
    completion = { documentation = { auto_show = true, auto_show_delay_ms = 300 } },
    sources = { default = { "lsp", "path", "snippets", "buffer" } },
    cmdline = { enabled = false },
  },
}
