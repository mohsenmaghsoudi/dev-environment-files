local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
local lock = require("mohsen.utils.plugin_lock")
lock.bootstrap(lazypath)
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
  { import = "mohsen.plugins" },
  { import = "mohsen.plugins.editor" },
  { import = "mohsen.plugins.ui" },
  { import = "mohsen.plugins.git" },
  { import = "mohsen.plugins.ai" },
  { import = "mohsen.plugins.debugging" },
  { import = "mohsen.plugins.languages" },
  { import = "mohsen.plugins.testing" },
  { import = "mohsen.plugins.backend" },
  { import = "mohsen.plugins.lsp" },
}, {
  checker = {
    enabled = true,
    notify = false,
  },
  change_detection = {
    notify = false,
  },
})

vim.api.nvim_create_user_command("PluginCheck", function()
  local ok, message = lock.check()
  vim.notify(message, ok and vim.log.levels.INFO or vim.log.levels.WARN)
end, { desc = "Compare installed plugin commits with lazy-lock.json" })
