return {
  "mistweaverco/kulala.nvim",
  -- The curl-based release works without a separate kulala-core installation.
  version = "5.3.4",
  ft = { "http", "rest" },
  opts = { global_keymaps = false, lsp = { filetypes = { "http", "rest" } } },
  keys = {
    {
      "<leader>Hs",
      function()
        require("kulala").run()
      end,
      desc = "Send HTTP request",
    },
    {
      "<leader>Ha",
      function()
        require("kulala").run_all()
      end,
      desc = "Send all requests",
    },
    {
      "<leader>Hb",
      function()
        require("kulala").scratchpad()
      end,
      desc = "HTTP scratchpad",
    },
    {
      "<leader>Hr",
      function()
        require("kulala").replay()
      end,
      desc = "Replay request",
    },
    {
      "<leader>Hq",
      function()
        require("kulala").close()
      end,
      desc = "Close response",
    },
  },
}
