return {
  {
    "williamboman/mason-lspconfig.nvim",
    opts = {
      -- roslyn.nvim already starts the C# server.
      automatic_enable = { exclude = { "roslyn_ls" } },
      ensure_installed = {
        "ts_ls",
        "html",
        "cssls",
        "tailwindcss",
        "lua_ls",
        "emmet_ls",
        "pyright",
        "ruff",
        "gopls",
        "jsonls",
        "bashls",
        "yamlls",
        "dockerls",
      },
    },
    dependencies = {
      {
        "williamboman/mason.nvim",
        opts = {
          ui = {
            icons = {
              package_installed = "✓",
              package_pending = "➜",
              package_uninstalled = "✗",
            },
          },
        },
      },
      "neovim/nvim-lspconfig",
    },
  },
  {
    "WhoIsSethDaniel/mason-tool-installer.nvim",
    opts = {
      ensure_installed = {
        "prettier",
        "stylua",
        "eslint_d",
        "debugpy",  -- Python debugger
        -- Go
        "delve",
        "golangci-lint",
        "gofumpt",
        "goimports",
        "gomodifytags", -- GoAddTag / GoRmTag
        "impl",         -- GoImpl
        "gotests",      -- table-driven test generator
        "iferr",        -- GoIfErr
        -- C#
        "roslyn-language-server",
        "csharpier",
        vim.fn.has("linux") == 1 and "netcoredbg" or nil,
      },
    },
    dependencies = { "williamboman/mason.nvim" },
  },
}
