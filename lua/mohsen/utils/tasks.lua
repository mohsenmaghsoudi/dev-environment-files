local env = require("mohsen.utils.env")
local M = {}

function M.start(cmd, cwd)
  local task = require("overseer").new_task({ cmd = cmd, cwd = cwd, env = env.values(cwd) })
  vim.t.backend_root = cwd
  task:start()
  task:open_output("horizontal")
  local buf = task:get_bufnr()
  if buf then
    vim.b[buf].backend_root = cwd
  end
  return task
end

function M.run_command()
  local cwd = env.root()
  local source = env.enabled(cwd) and ".env" or "shell"
  local cmd = vim.trim(vim.fn.input(("Run in %s [%s]: "):format(vim.fn.fnamemodify(cwd, ":~"), source)))
  if cmd ~= "" then
    return M.start(cmd, cwd)
  end
end

function M.migrations(tool, project, startup)
  local python = tool == "alembic"
  local py = require("mohsen.utils.python")
  local cwd = python and py.root() or vim.fs.dirname(startup)
  local target = python and cwd or (project .. " via " .. startup)
  local choices = python and { "current", "history", "revision --autogenerate", "upgrade head" }
    or { "migrations list", "migrations add", "database update" }
  vim.ui.select(choices, { prompt = tool .. " in " .. target }, function(action)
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
      if vim.fn.confirm("Apply migrations using " .. target .. "?", "&Apply\n&Cancel", 2) ~= 1 then
        return
      end
    end
    if project then
      vim.list_extend(cmd, { "--project", project, "--startup-project", startup })
    end
    M.start(cmd, cwd)
  end)
end

return M
