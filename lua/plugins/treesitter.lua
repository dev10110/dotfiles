-- Treesitter (main branch: parsers only; highlighting is started by Neovim itself)
local languages = { "cpp", "julia" }

return {
	"nvim-treesitter/nvim-treesitter",
	branch = "main",
	lazy = false,
	build = ":TSUpdate",
	config = function()
		-- building parsers needs the tree-sitter CLI (>= 0.26.1); no-op if already installed
		if vim.fn.executable("tree-sitter") == 1 then
			require("nvim-treesitter").install(languages)
		end

		vim.api.nvim_create_autocmd("FileType", {
			pattern = languages,
			callback = function()
				pcall(vim.treesitter.start)
			end,
		})
	end,
}
