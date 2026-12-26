-- mini.clue: pause after a prefix key (<leader>, g, z, ]...) to see the keys that can follow
return {
  "nvim-mini/mini.clue",
  event = "VeryLazy",
  config = function()
    local miniclue = require("mini.clue")
    miniclue.setup({
      window = { delay = 250, config = { width = "auto" } },
      triggers = {
        { mode = "n", keys = "<Leader>" },
        { mode = "x", keys = "<Leader>" },
        { mode = "n", keys = "g" },
        { mode = "x", keys = "g" },
        { mode = "n", keys = "z" },
        { mode = "x", keys = "z" },
        { mode = "n", keys = "[" },
        { mode = "n", keys = "]" },
        { mode = "n", keys = "<C-w>" },
        { mode = "n", keys = "s" },
        { mode = "i", keys = "<C-x>" },
        -- marks and registers
        { mode = "n", keys = "'" },
        { mode = "n", keys = "`" },
        { mode = "x", keys = "'" },
        { mode = "x", keys = "`" },
        { mode = "n", keys = '"' },
        { mode = "x", keys = '"' },
        { mode = "i", keys = "<C-r>" },
        { mode = "c", keys = "<C-r>" },
      },
      clues = {
        miniclue.gen_clues.builtin_completion(),
        miniclue.gen_clues.g(),
        miniclue.gen_clues.marks(),
        miniclue.gen_clues.registers(),
        miniclue.gen_clues.windows(),
        miniclue.gen_clues.z(),
        { mode = "n", keys = "]c", desc = "Next diff change" },
        { mode = "n", keys = "[c", desc = "Prev diff change" },
        { mode = "n", keys = "<Leader>c", desc = "+Copy path" },
        { mode = "n", keys = "<Leader>d", desc = "+Debug" },
        { mode = "n", keys = "<Leader>f", desc = "+Files" },
        { mode = "n", keys = "<Leader>g", desc = "+Git" },
        { mode = "n", keys = "<Leader>h", desc = "+Hunks" },
        { mode = "n", keys = "<Leader>o", desc = "+Build tasks" },
        { mode = "n", keys = "<Leader>s", desc = "+Search" },
      },
    })
  end,
}
