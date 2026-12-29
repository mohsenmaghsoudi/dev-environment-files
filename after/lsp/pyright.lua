-- after/lsp/pyright.lua
-- ══════════════════════════════════════════════════════════════
--  تنظیمات pyright برای پایتون.
--  ruff مسئول lint/format است؛ pyright فقط type-check و ناوبری.
--  inlay hints عمداً تنظیم نشده (pyright پشتیبانی خوبی ندارد).
-- ══════════════════════════════════════════════════════════════
return {
  root_dir = function(buf, on_dir)
    on_dir(require("mohsen.utils.python").root(buf))
  end,
  before_init = function(_, config)
    local python = require("mohsen.utils.python")
    local settings = config.settings.python
    settings.pythonPath = settings.pythonPath or python.project_python(config.root_dir or python.root())
  end,
  settings = {
    pyright = {
      disableOrganizeImports = true, -- این کار را ruff انجام می‌دهد
    },
    python = {
      analysis = {
        typeCheckingMode       = "basic", -- basic | strict | off
        autoSearchPaths        = true,
        useLibraryCodeForTypes = true,
        autoImportCompletions  = true,
        diagnosticMode         = "openFilesOnly",
      },
    },
  },
}
