return {
  "stevearc/overseer.nvim",
  opts = {},
  cmd = { "OverseerRun", "OverseerToggle", "OverseerOpen", "OverseerShell" },
  keys = {
    {
      "<leader>oe",
      function()
        require("mohsen.utils.tasks").toggle_env()
      end,
      desc = "Toggle .env for project tasks",
    },
    { "<leader>or", "<cmd>OverseerRun<cr>", desc = "Run project task" },
    { "<leader>ot", "<cmd>OverseerToggle<cr>", desc = "Toggle task list" },
    { "<leader>os", "<cmd>OverseerShell<cr>", desc = "New shell task" },
  },
}
