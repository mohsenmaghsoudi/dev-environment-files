return {
  "kristijanhusak/vim-dadbod-ui",
  dependencies = {
    { "tpope/vim-dadbod", cmd = "DB" },
    {
      "kristijanhusak/vim-dadbod-completion",
      ft = { "sql", "mysql", "plsql" },
      dependencies = "tpope/vim-dadbod",
    },
  },
  cmd = { "DBUI", "DBUIToggle", "DBUIAddConnection", "DBUIFindBuffer" },
  init = function()
    vim.g.db_ui_use_nerd_fonts = 1
  end,
  keys = {
    { "<leader>Bb", "<cmd>DBUIToggle<cr>", desc = "Toggle database explorer" },
    { "<leader>Ba", "<cmd>DBUIAddConnection<cr>", desc = "Add database connection" },
    { "<leader>Bf", "<cmd>DBUIFindBuffer<cr>", desc = "Locate SQL buffer" },
  },
}
