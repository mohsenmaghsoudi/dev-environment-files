return {
  "linux-cultist/venv-selector.nvim",
  dependencies = { "neovim/nvim-lspconfig", "mfussenegger/nvim-dap-python" },
  ft = "python",
  keys = { { "<leader>Pv", "<cmd>VenvSelect<cr>", desc = "Python: Select venv" } },
  opts = {
    hooks = {
      function(path, kind, buf)
        require("mohsen.utils.python").remember_selection(path, buf)
        return require("venv-selector.hooks").dynamic_python_lsp_hook(path, kind, buf)
      end,
    },
    options = {
      set_environment_variables = false,
      activate_venv_in_terminal = false,
    },
  },
}
