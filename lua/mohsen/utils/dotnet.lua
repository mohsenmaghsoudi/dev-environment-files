local M = {}
local selected = {}

local function is_solution(name)
  return name:match("%.slnx?$") ~= nil
end

local function is_project(name)
  return name:match("%.[cf]sproj$") ~= nil
end

local function root()
  return vim.fs.root(0, is_solution)
    or vim.fs.root(0, ".git")
    or vim.fs.root(0, is_project)
    or vim.fn.getcwd()
end

function M.project()
  local project = selected[root()]
  if project and vim.fn.filereadable(project) == 1 then
    return project
  end
  return vim.fs.find(
    is_project,
    { path = vim.fs.dirname(vim.api.nvim_buf_get_name(0)), upward = true, type = "file" }
  )[1]
end

function M.directory()
  local project = M.project()
  return project and vim.fs.dirname(project) or root()
end

function M.select()
  local base = root()
  local projects = vim.fs.find(is_project, {
    path = base,
    type = "file",
    limit = math.huge,
    skip = function(dir)
      return vim.tbl_contains({ "bin", "obj", ".git", "node_modules", ".venv" }, vim.fs.basename(dir))
    end,
  })
  if #projects == 0 then
    return vim.notify("No .NET projects under " .. base, vim.log.levels.WARN)
  end
  table.sort(projects)
  vim.ui.select(projects, {
    prompt = "Startup project",
    format_item = function(path)
      return vim.fs.relpath(base, path)
    end,
  }, function(project)
    if project then
      selected[base] = project
      vim.notify("Startup project: " .. project)
    end
  end)
end

function M.run(action)
  local project = M.project()
  if not project then
    return vim.notify("Select a startup project with <Space>Cp first")
  end
  local cwd = vim.fs.dirname(project)
  local cmd = { "dotnet", action }
  if action == "build" then
    table.insert(cmd, project)
  else
    vim.list_extend(cmd, { "--project", project })
  end
  if action == "watch" then
    table.insert(cmd, "run")
  end
  require("mohsen.utils.tasks").start(cmd, cwd)
end

function M.packages()
  local project = M.project()
  if not project then
    return vim.notify("Select a startup project with <Space>Cp first")
  end
  vim.ui.select({ "list", "add", "remove" }, { prompt = "NuGet packages" }, function(action)
    if not action then
      return
    end
    local cmd = { "dotnet", action, project, "package" }
    if action ~= "list" then
      local name = vim.trim(vim.fn.input("Package ID: "))
      if not name:match("^[%w_][%w_.%-]*$") then
        return
      end
      table.insert(cmd, name)
    end
    require("mohsen.utils.tasks").start(cmd, vim.fs.dirname(project))
  end)
end

-- Read only Project profiles. IIS Express and Docker profiles have different launchers.
function M.profile(build)
  local cwd = M.directory()
  local path = cwd .. "/Properties/launchSettings.json"
  if vim.fn.filereadable(path) == 0 then
    return vim.notify("No " .. path, vim.log.levels.WARN)
  end
  local ok, settings = pcall(vim.json.decode, table.concat(vim.fn.readfile(path), "\n"))
  if not ok or type(settings) ~= "table" or type(settings.profiles) ~= "table" then
    return vim.notify("Expected JSON with profiles in " .. path, vim.log.levels.WARN)
  end
  local names = vim.tbl_filter(function(name)
    return settings.profiles[name].commandName == "Project"
  end, vim.tbl_keys(settings.profiles))
  if #names == 0 then
    return vim.notify("No Project profiles in " .. path)
  end
  table.sort(names)
  local project = M.project()
  vim.ui.select(names, { prompt = "Debug launch profile" }, function(name)
    if not name then
      return
    end
    local profile = settings.profiles[name]
    local env = profile.environmentVariables or vim.empty_dict()
    if profile.applicationUrl then
      env.ASPNETCORE_URLS = profile.applicationUrl
    end
    local work = profile.workingDirectory or cwd
    if not vim.startswith(work, "/") then
      work = vim.fs.joinpath(cwd, work)
    end
    require("dap").run({
      type = "coreclr",
      request = "launch",
      name = name,
      program = function()
        return build(cwd, project)
      end,
      cwd = work,
      env = env,
      console = "integratedTerminal",
      args = require("dap.utils").splitstr(profile.commandLineArgs or ""),
    })
  end)
end

return M
