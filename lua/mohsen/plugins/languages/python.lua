return {
  "linux-cultist/venv-selector.nvim",
  dependencies = { "neovim/nvim-lspconfig", "mfussenegger/nvim-dap-python" },
  ft = "python",
  keys = { { "<leader>Pv", "<cmd>VenvSelect<cr>", desc = "Python: Select venv" } },
  opts = {},
}
