return {
  "andythigpen/nvim-coverage",
  main = "coverage",
  dependencies = { "nvim-lua/plenary.nvim" },
  cmd = {
    "Coverage",
    "CoverageLoad",
    "CoverageSummary",
    "CoverageToggle",
    "CoverageClear",
    "CoverageLoadLcov",
  },
  opts = {},
  keys = {
    {
      "<leader>Tc",
      function()
        if vim.bo.filetype == "python" then
          local file = require("mohsen.utils.python").root() .. "/coverage.lcov"
          require("coverage").load_lcov(file, true)
        else
          require("coverage").load(true)
        end
      end,
      desc = "Load coverage report",
    },
    { "<leader>TC", "<cmd>CoverageSummary<cr>", desc = "Coverage summary" },
    { "<leader>Tv", "<cmd>CoverageToggle<cr>", desc = "Toggle coverage signs" },
  },
}
