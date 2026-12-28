return {
  settings = { json = {} },
  before_init = function(_, config)
    config.settings.json = vim.tbl_deep_extend("force", config.settings.json or {}, {
      schemas = require("schemastore").json.schemas(),
      validate = { enable = true },
    })
  end,
}
