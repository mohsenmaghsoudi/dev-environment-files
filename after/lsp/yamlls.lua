return {
  before_init = function(_, config)
    config.settings.yaml = vim.tbl_deep_extend("force", config.settings.yaml or {}, {
      schemaStore = { enable = false, url = "" },
      schemas = require("schemastore").yaml.schemas(),
    })
  end,
}
