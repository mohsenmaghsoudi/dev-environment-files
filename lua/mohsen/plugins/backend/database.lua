-- Keep Dadbod's shell and saved connections intact. Only the project entry
-- changes when switching projects or re-reading a trusted .env.
local function connection(root)
  local values = require("mohsen.utils.env").values(root)
  if not values or not values.DBUI_URL or values.DBUI_URL == "" or values.DBUI_URL:find("#nvim-", 1, true) then
    return
  end
  local name = values.DBUI_NAME
  if not name or name == "" then
    name = vim.fs.basename(root)
  end
  if values.DBUI_URL == vim.env.DBUI_URL and name == vim.env.DBUI_NAME then
    return
  end
  if vim.env.DBUI_URL and vim.env.DBUI_URL ~= "" then
    name = name .. " (.env)"
  end
  return { name = name, url = values.DBUI_URL }
end

local project, original
local function sync_project(root)
  local entry = connection(root)
  if vim.deep_equal(project, entry) then
    return
  end
  if not project then
    original = vim.g.dbs
  end
  project = entry
  if entry then
    local dbs = vim.deepcopy(original or {})
    require("mohsen.utils.db_profiles").add(dbs, entry.name, entry.url, true)
    vim.g.dbs = dbs
  else
    vim.g.dbs = original
  end

  -- Dadbod caches connections even after closing the drawer. Refresh that
  -- list without resetting existing SQL buffers or changing their targets.
  if vim.fn.exists("*db_ui#drawer#get") == 1 then
    vim.cmd([[
      if !empty(db_ui#drawer#get())
        call db_ui#drawer#get().dbui.populate_dbs()
        call db_ui#drawer#get().render()
      endif
    ]])
  end
end

local function toggle()
  if vim.bo.filetype ~= "dbui" and not vim.b.dbui_db_key_name then
    sync_project(require("mohsen.utils.env").root())
  end
  vim.cmd.DBUIToggle()
end

return {
  "kristijanhusak/vim-dadbod-ui",
  dependencies = {
    { "tpope/vim-dadbod", cmd = "DB" },
    {
      "kristijanhusak/vim-dadbod-completion",
      ft = { "sql", "mysql", "plsql" },
      dependencies = "tpope/vim-dadbod",
    },
  },
  cmd = { "DBUI", "DBUIToggle", "DBUIAddConnection", "DBUIFindBuffer" },
  init = function()
    vim.g.db_ui_use_nerd_fonts = 1
    require("mohsen.utils.db_profiles").setup()
    vim.api.nvim_create_autocmd("User", {
      pattern = "ProjectEnvChanged",
      callback = function(event)
        sync_project(event.data)
      end,
    })
  end,
  keys = {
    { "<leader>Bb", toggle, desc = "Toggle database explorer" },
    { "<leader>Bp", "<cmd>DBProfiles<cr>", desc = "Edit database profiles" },
    { "<leader>Ba", "<cmd>DBUIAddConnection<cr>", desc = "Add database connection" },
    { "<leader>Bf", "<cmd>DBUIFindBuffer<cr>", desc = "Locate SQL buffer" },
  },
}
