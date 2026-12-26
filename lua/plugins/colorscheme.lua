-- colorscheme (flavours: latte is light; frappe, macchiato and mocha get darker)
return {
	"catppuccin/nvim",
	name = "catppuccin",
	lazy = false,
	priority = 1000, -- before other plugins, so they pick up its colours
	opts = {
		integrations = {
			blink_cmp = true,
			dap = true,
			dap_ui = true,
			diffview = true,
			fidget = true,
			mason = true,
			mini = { enabled = true },
			overseer = true,
			snacks = { enabled = true },
		},
	},
	config = function(_, opts)
		require("catppuccin").setup(opts)
		vim.cmd.colorscheme("catppuccin-mocha")
	end,
}
