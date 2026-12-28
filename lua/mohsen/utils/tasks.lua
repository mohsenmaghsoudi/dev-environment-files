local M = {}

-- Opt in per directory and per session. Never source project files as shell code.
local enabled = {}
function M.toggle_env()
  local cwd
  if vim.bo.filetype == "python" then
    cwd = require("mohsen.utils.python").root()
  elseif vim.bo.filetype == "cs" then
    cwd = require("mohsen.utils.dotnet").directory()
  else
    cwd = vim.fn.getcwd()
  end
  local path = cwd .. "/.env"
  if not enabled[cwd] and vim.fn.filereadable(path) == 0 then
    return vim.notify("No " .. path)
  end
  enabled[cwd] = not enabled[cwd]
  vim.notify((enabled[cwd] and "Enabled " or "Disabled ") .. path .. " for backend tasks")
end

local function environment(cwd)
  local env = {}
  if not enabled[cwd] or vim.fn.filereadable(cwd .. "/.env") == 0 then
    return
  end
  for _, line in ipairs(vim.fn.readfile(cwd .. "/.env")) do
    local key, value = line:match("^%s*([%a_][%w_]*)%s*=%s*(.*)$")
    if key then
      env[key] = vim.trim(value):gsub("^'(.*)'$", "%1"):gsub('^"(.*)"$', "%1")
    end
  end
  return env
end

function M.start(cmd, cwd)
  local task = require("overseer").new_task({ cmd = cmd, cwd = cwd, env = environment(cwd) })
  task:start()
  task:open_output("horizontal")
  return task
end

function M.migrations(tool)
  local python = tool == "alembic"
  local py = require("mohsen.utils.python")
  local cwd = python and py.root() or require("mohsen.utils.dotnet").directory()
  local choices = python and { "current", "history", "revision --autogenerate", "upgrade head" }
    or { "migrations list", "migrations add", "database update" }
  vim.ui.select(choices, { prompt = tool .. " in " .. cwd }, function(action)
    if not action then
      return
    end
    local cmd = python and { py.executable(cwd), "-m", "alembic" } or { "dotnet", "ef" }
    vim.list_extend(cmd, vim.split(action, " "))
    if action == "revision --autogenerate" or action == "migrations add" then
      local name = vim.trim(vim.fn.input("Migration name: "))
      if name == "" then
        return
      end
      if python then
        table.insert(cmd, "-m")
      end
      table.insert(cmd, name)
    elseif action == "upgrade head" or action == "database update" then
      if
        vim.fn.confirm(
          "Apply migrations using the database configured in " .. cwd .. "?",
          "&Apply\n&Cancel",
          2
        ) ~= 1
      then
        return
      end
    end
    M.start(cmd, cwd)
  end)
end

return M
