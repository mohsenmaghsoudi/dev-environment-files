return {
  "folke/which-key.nvim",
  event = "VeryLazy",
  init = function()
    vim.o.timeout = true
    vim.o.timeoutlen = 500
  end,
  opts = {
    spec = {
      { "<leader>H", group = "HTTP" },
      { "<leader>B", group = "Database" },
      { "<leader>o", group = "Tasks" },
      { "<leader>T", group = "Testing" },
      { "<leader>G", group = "Go" },
      { "<leader>P", group = "Python" },
      { "<leader>C", group = "C# / .NET" },
      { "<leader>d", group = "Debug" },
      { "<leader>f", group = "Find" },
      { "<leader>x", group = "Diagnostics" },
      { "<leader>h", group = "Git hunks" },
    },
  },
}
