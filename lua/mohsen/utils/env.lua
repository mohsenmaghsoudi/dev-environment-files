local M = {}
local enabled = {}

-- A standalone file belongs to its own directory, even when :pwd is elsewhere.
function M.source_dir(source)
  local path = type(source) == "string" and source or vim.api.nvim_buf_get_name(source)
  if path == "" then
    return vim.fn.getcwd()
  end
  return vim.fn.isdirectory(path) == 1 and path or vim.fs.dirname(path)
end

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
      { { ".env", ".env.example", ".git", "package.json", "Cargo.toml", "pom.xml", "composer.json" } }
    ) or vim.fs.dirname(file)
  end
  return vim.fn.getcwd()
end

function M.enabled(root)
  return enabled[root] and vim.fn.filereadable(vim.fs.joinpath(root, ".env")) == 1
end

local function read_values(path)
  local env = {}
  for _, line in ipairs(vim.fn.readfile(path)) do
    local key, value = line:gsub("^%s*export%s+", ""):match("^%s*([%a_][%w_]*)%s*=%s*(.*)$")
    if key then
      value = vim.trim(value)
      env[key] = value:match("^'(.*)'$") or value:match('^"(.*)"$') or value
    end
  end
  return env
end

-- Pass only overrides to jobstart/Overseer. The child inherits everything else.
function M.values(root)
  if M.enabled(root) then
    return read_values(vim.fs.joinpath(root, ".env"))
  end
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

local supported = { python = true, debugpy = true, go = true, coreclr = true, netcoredbg = true }
local original_launch = setmetatable({}, { __mode = "k" })

local function absolute(path, base)
  if type(path) ~= "string" or path == "" then
    return nil
  end
  if base and not vim.startswith(path, "/") then
    path = vim.fs.joinpath(base, path)
  end
  return vim.fs.normalize(vim.fs.abspath(path), { expand_env = false })
end

-- Called by the adapter after nvim-dap has resolved functions and placeholders.
function M.debug_config(config)
  config = original_launch[config] or config
  if config.request ~= "launch" or not supported[config.type] then
    return config
  end
  local cwd = absolute(config.cwd)
  local program = absolute(config.program, cwd)
  local project, explicit_file
  local out = vim.tbl_extend("force", {}, config)
  out._project_root = nil
  if config.type == "python" or config.type == "debugpy" then
    local python = require("mohsen.utils.python")
    -- Module launches (including doctest) may only supply the file in args.
    project = config._project_root or python.root(program or cwd)
    if not program and not cwd and config.module then
      out.cwd = project
    end
    if not config.python and not config.pythonPath then
      out.pythonPath = python.executable(project)
    end
    -- For a relative envFile, pin the same base in the launch request.
    -- Otherwise debugpy can change cwd to the program's directory.
    local file = config.envFile
    if type(file) == "string" and file ~= "" and not vim.startswith(file, "/") then
      out.cwd = absolute(out.cwd) or vim.fn.getcwd()
    end
    explicit_file = absolute(file, out.cwd)
    -- Parse KEY= ourselves and prevent dap-python from loading ./.env again.
    out.envFile = vim.fn.has("win32") == 1 and "NUL" or "/dev/null"
  elseif config.type == "go" then
    project = config._project_root or require("mohsen.utils.go").root(program or cwd or vim.fn.getcwd())
  else
    local dotnet = require("mohsen.utils.dotnet")
    project = config._project_root
      or (program and (dotnet.project_dir(program) or vim.fs.dirname(program)))
      or cwd
      or dotnet.directory()
  end
  local values = M.values(project)
  if explicit_file and vim.fn.filereadable(explicit_file) == 1 then
    values = vim.tbl_extend("force", values or {}, read_values(explicit_file))
  end
  if config.env or (values and next(values)) then
    out.env = vim.tbl_extend("force", values or {}, config.env or {})
  end
  original_launch[out] = config
  return out
end

local function with_environment(adapter)
  local enrich = adapter.enrich_config
  local wrapped = vim.tbl_extend("force", {}, adapter)
  wrapped.enrich_config = function(config, done)
    local launch = M.debug_config(config)
    if not enrich then
      return done(launch)
    end
    return enrich(launch, function(final)
      if launch ~= config then
        original_launch[final] = original_launch[launch]
      end
      done(final)
    end)
  end
  return wrapped
end

function M.setup_dap(dap)
  -- Neotest can re-register dap-go on each test. This listener only installs
  -- adapter wrappers. It never needs to run before or after another listener.
  local installed = {}
  dap.listeners.on_config["mohsen.project_env"] = function(config)
    local name = config.type
    local adapter = dap.adapters[name]
    if supported[name] and adapter and adapter ~= installed[name] then
      if type(adapter) == "function" then
        installed[name] = function(callback, ...)
          return adapter(function(definition)
            callback(with_environment(definition))
          end, ...)
        end
      else
        installed[name] = with_environment(adapter)
      end
      dap.adapters[name] = installed[name]
    end
    return config
  end
  -- Keep the reusable launch separate from the request sent to the adapter.
  -- Otherwise dap.restart() can treat old .env as explicit overrides.
  dap.listeners.on_session["mohsen.project_env"] = function(_, session)
    if session and original_launch[session.config] then
      session.config = original_launch[session.config]
    end
  end
end

return M
