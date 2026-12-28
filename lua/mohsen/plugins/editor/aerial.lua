return {
  "stevearc/aerial.nvim",
  opts = { backends = { "lsp", "treesitter", "markdown", "man" } },
  cmd = { "AerialOpen", "AerialToggle" },
  keys = { { "<leader>fo", "<cmd>AerialToggle!<cr>", desc = "File outline" } },
}
