-- Treesitter (main branch): parsers install themselves the first time a language is opened
local function start(buf, lang)
	if vim.api.nvim_buf_is_valid(buf) and vim.treesitter.language.add(lang) then
		pcall(vim.treesitter.start, buf, lang)
	end
end

return {
	"nvim-treesitter/nvim-treesitter",
	branch = "main",
	lazy = false,
	build = ":TSUpdate",
	config = function()
		local ts = require("nvim-treesitter")
		vim.api.nvim_create_autocmd("FileType", {
			callback = function(ev)
				local lang = vim.treesitter.language.get_lang(ev.match)
				if not lang then
					return
				end
				if vim.list_contains(ts.get_installed("parsers"), lang) then
					start(ev.buf, lang)
				-- building parsers needs the tree-sitter CLI (>= 0.26.1)
				elseif vim.fn.executable("tree-sitter") == 1 and vim.list_contains(ts.get_available(), lang) then
					ts.install({ lang }):await(vim.schedule_wrap(function()
						start(ev.buf, lang)
					end))
				end
			end,
		})
	end,
	keys = {
		{
			"<C-Space>",
			function() require("vim.treesitter._select").select_parent(vim.v.count1) end,
			mode = { "n", "x", "o" },
			desc = "Select outer syntax node",
		},
	},
}
