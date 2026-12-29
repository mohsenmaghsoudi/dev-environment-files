return {
  "stevearc/overseer.nvim",
  opts = {},
  cmd = { "OverseerRun", "OverseerToggle", "OverseerOpen", "OverseerShell" },
  keys = {
    {
      "<leader>oe",
      function()
        require("mohsen.utils.env").toggle()
      end,
      desc = "Toggle project .env for tasks and Dadbod",
    },
    {
      "<leader>ox",
      function()
        require("mohsen.utils.tasks").run_command()
      end,
      desc = "Run command with project environment",
    },
    { "<leader>or", "<cmd>OverseerRun<cr>", desc = "Run project task" },
    { "<leader>ot", "<cmd>OverseerToggle<cr>", desc = "Toggle task list" },
    { "<leader>os", "<cmd>OverseerShell<cr>", desc = "New shell task" },
  },
}
