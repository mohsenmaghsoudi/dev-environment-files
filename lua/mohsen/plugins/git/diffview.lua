return {
	"sindrets/diffview.nvim",
	cmd = { "DiffviewOpen", "DiffviewClose", "DiffviewFileHistory" },
	keys = {
		{ "<leader>gd", "<cmd>DiffviewOpen<cr>", desc = "Review: working tree diff" },
		{ "<leader>gh", "<cmd>DiffviewFileHistory %<cr>", desc = "Review: file history" },
		{ "<leader>gq", "<cmd>DiffviewClose<cr>", desc = "Review: close" },
	},
}
