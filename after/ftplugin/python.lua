local python = require("mohsen.utils.python")
local function map(key, fn, desc)
  vim.keymap.set("n", "<leader>P" .. key, fn, { buffer = true, desc = "Python: " .. desc })
end

map("r", function()
  vim.cmd.update()
  python.run({ vim.api.nvim_buf_get_name(0) })
end, "Run file")
map("i", function()
  python.run({})
end, "REPL")
map("e", function()
  vim.notify(python.executable())
end, "Show interpreter")
map("F", function()
  python.server("flask")
end, "Flask with reload")
map("U", function()
  python.server("uvicorn")
end, "FastAPI with reload")
map("o", function()
  vim.lsp.buf.code_action({ context = { only = { "source.organizeImports" } }, apply = true })
end, "Organize imports")
map("f", function()
  vim.lsp.buf.code_action({ context = { only = { "source.fixAll" } }, apply = true })
end, "Ruff fix all")
map("t", function()
  vim.cmd.update()
  python.run({ "-m", "pytest", "-v", vim.api.nvim_buf_get_name(0) })
end, "Pytest file")
map("a", function()
  vim.cmd.update()
  python.run({ "-m", "pytest", "-v" })
end, "Pytest project")
map("n", function()
  vim.cmd.update()
  require("neotest").run.run()
end, "Pytest nearest")
map("C", function()
  vim.cmd.update()
  require("mohsen.utils.tasks").start(
    {
      python.executable(),
      "-m",
      "pytest",
      "--cov=.",
      "--cov-report=term-missing",
      "--cov-report=lcov:coverage.lcov",
    },
    python.root()
  )
end, "Pytest with coverage")
map("M", function()
  require("mohsen.utils.tasks").migrations("alembic")
end, "Alembic migrations")
