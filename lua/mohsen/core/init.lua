require("mohsen.core.options")
require("mohsen.core.autocmds")
require("mohsen.core.keymaps")

vim.api.nvim_create_user_command("BackendGuide", function()
  vim.cmd.sview(vim.fn.fnameescape(vim.fn.stdpath("config") .. "/README.md"))
end, { desc = "Open the backend workflow and shortcut guide" })
