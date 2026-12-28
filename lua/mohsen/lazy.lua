local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.uv.fs_stat(lazypath) then
  vim.fn.system({
    "git",
    "clone",
    "--filter=blob:none",
    "https://github.com/folke/lazy.nvim.git",
    "--branch=stable", -- latest stable release
    lazypath,
  })
end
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
