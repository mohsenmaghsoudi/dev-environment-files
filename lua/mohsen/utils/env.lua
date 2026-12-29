local M = {}
local enabled = {}

function M.root()
  local ft = vim.bo.filetype
  if ft == "python" then
    return require("mohsen.utils.python").root()
  elseif ft == "cs" then
    return require("mohsen.utils.dotnet").directory()
  elseif vim.tbl_contains({ "go", "gomod", "gowork", "gotmpl" }, ft) then
    return require("mohsen.utils.go").root()
  end
  -- A .NET solution often keeps requests.http alongside the project folder.
  if ft == "http" then
    local dir = vim.fs.dirname(vim.api.nvim_buf_get_name(0))
    local root = vim.t.backend_root
    if root and (root == dir or vim.fs.dirname(root) == dir) then
      return root
    end
    return dir
  end
  if vim.b.backend_root then
    return vim.b.backend_root
  end
  -- Commands for other languages run from the project, even in nested files.
  local file = vim.api.nvim_buf_get_name(0)
  if vim.bo.buftype == "" and file ~= "" then
    return vim.fs.root(
      0,
      { ".env", ".env.example", ".git", "package.json", "Cargo.toml", "pom.xml", "composer.json" }
    ) or vim.fs.dirname(file)
  end
  return vim.fn.getcwd()
end

function M.enabled(root)
  return enabled[root] and vim.fn.filereadable(vim.fs.joinpath(root, ".env")) == 1
end

-- Pass only overrides to jobstart/Overseer. The child inherits everything else.
function M.values(root)
  if not M.enabled(root) then
    return
  end
  local env = {}
  for _, line in ipairs(vim.fn.readfile(vim.fs.joinpath(root, ".env"))) do
    local key, value = line:gsub("^%s*export%s+", ""):match("^%s*([%a_][%w_]*)%s*=%s*(.*)$")
    if key then
      value = vim.trim(value)
      env[key] = value:match("^'(.*)'$") or value:match('^"(.*)"$') or value
    end
  end
  return env
end

function M.toggle()
  local root = M.root()
  local path = vim.fs.joinpath(root, ".env")
  if not enabled[root] and vim.fn.filereadable(path) == 0 then
    return vim.notify("No " .. path .. " — using inherited variables")
  end
  enabled[root] = not enabled[root]
  vim.t.backend_root = root
  vim.notify((enabled[root] and "Enabled " or "Disabled ") .. path .. " for project runs and Dadbod")
  vim.api.nvim_exec_autocmds("User", { pattern = "ProjectEnvChanged", data = root })
end

-- Keep explicit launch profile values above .env, and leave attach sessions alone.
function M.debug_config(config)
  if config.request ~= "launch" then
    return config
  end
  local cwd = type(config.cwd) == "string" and config.cwd:sub(1, 1) == "/" and config.cwd or nil
  local project
  if config.type == "python" or config.type == "debugpy" then
    project = require("mohsen.utils.python").root(cwd)
  elseif config.type == "go" then
    local program = type(config.program) == "string" and config.program:sub(1, 1) == "/" and config.program
    project = require("mohsen.utils.go").root(program or cwd)
  elseif config.type == "coreclr" or config.type == "netcoredbg" then
    project = config._project_root or cwd or require("mohsen.utils.dotnet").directory()
  else
    return config
  end
  local out = vim.tbl_extend("force", {}, config)
  out._project_root = nil
  if config.type == "python" or config.type == "debugpy" then
    -- dap-python otherwise reads ./.env even when the toggle is off.
    out.envFile = config.envFile or (vim.fn.has("win32") == 1 and "NUL" or "/dev/null")
  end
  local values = M.values(project)
  if values and next(values) then
    out.env = vim.tbl_extend("force", values, config.env or {})
  end
  return out
end

return M
