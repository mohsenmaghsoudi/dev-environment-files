local group = vim.api.nvim_create_augroup("MohsenBuffers", { clear = true })

vim.filetype.add({
  extension = { j2 = "jinja", jinja2 = "jinja", http = "http", rest = "http" },
  pattern = { [".*/templates/.*%.html"] = "jinja" },
})

vim.api.nvim_create_autocmd("FileType", {
  group = group,
  pattern = { "go", "gomod", "gowork", "gotmpl", "cs", "python" },
  callback = function(ev)
    local bo = vim.bo[ev.buf]
    bo.expandtab = bo.filetype == "cs" or bo.filetype == "python"
    bo.tabstop, bo.shiftwidth, bo.softtabstop = 4, 4, 4
  end,
})

-- Keep local environment files out of persistent undo history.
vim.api.nvim_create_autocmd({ "BufReadPre", "BufNewFile", "BufWritePre" }, {
  group = group,
  pattern = { ".env", ".env.*" },
  callback = function(ev)
    vim.bo[ev.buf].undofile = false
  end,
})

vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter", "CursorHold", "TermLeave" }, {
  group = group,
  callback = function()
    if vim.fn.mode() ~= "c" then
      vim.cmd("checktime")
    end
  end,
})
