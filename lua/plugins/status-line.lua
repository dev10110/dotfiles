-- status line
return {
	"https://github.com/nvim-lualine/lualine.nvim",
	event = "VeryLazy",
	config = function()
		require("lualine").setup({
			sections = {
				lualine_x = {
					function() return require("config.cmake").progress() end,
					"encoding",
					"fileformat",
					"filetype",
				},
			},
		})
	end,
}
