local M = {}
local selected = {}

local function is_solution(name)
  return name:match("%.slnx?$") ~= nil
end

local function is_project(name)
  return name:match("%.[cf]sproj$") ~= nil
end

local function root(source)
  source = source or 0
  return vim.fs.root(source, is_solution)
    or vim.fs.root(source, ".git")
    or vim.fs.root(source, is_project)
    or vim.fn.getcwd()
end

local function projects_in(dir, recursive)
  local paths = {}
  local ignore = { "bin", "obj", ".git", "node_modules", ".venv", "venv" }
  for name, kind in
    vim.fs.dir(dir, {
      depth = recursive and math.huge or 1,
      skip = function(path)
        return not vim.tbl_contains(ignore, vim.fs.basename(path))
      end,
    })
  do
    if kind == "file" and is_project(name) then
      table.insert(paths, vim.fs.joinpath(dir, name))
    end
  end
  table.sort(paths)
  return paths
end

function M.project_dir(source)
  return vim.fs.root(source or 0, is_project)
end

local function current_projects()
  local dir = M.project_dir()
  return dir and projects_in(dir, false) or {}
end

function M.startup(source)
  local project = selected[root(source)]
  if project and vim.fn.filereadable(project) == 1 then
    return project
  end
end

function M.project()
  return M.startup() or current_projects()[1]
end

function M.directory()
  local project = M.project()
  return project and vim.fs.dirname(project) or root()
end

local function choose_project(base, projects, prompt, callback)
  if #projects == 0 then
    return vim.notify("No .NET projects under " .. base, vim.log.levels.WARN)
  end
  if #projects == 1 then
    return callback(projects[1])
  end
  vim.ui.select(projects, {
    prompt = prompt,
    format_item = function(path)
      return vim.fs.relpath(base, path)
    end,
  }, function(project)
    if project then
      callback(project)
    end
  end)
end

function M.select()
  local base = root()
  choose_project(base, projects_in(base, true), "Startup project", function(project)
    selected[base] = project
    vim.notify("Startup project: " .. project)
  end)
end

function M.migrations()
  local base = root()
  local projects = projects_in(base, true)
  choose_project(base, projects, "EF Core target project", function(project)
    -- Suggest the regular startup project, but keep this choice local to EF.
    local preferred = vim.tbl_contains(projects, selected[base]) and selected[base] or project
    local choices = { preferred }
    for _, path in ipairs(projects) do
      if path ~= preferred then
        table.insert(choices, path)
      end
    end
    choose_project(base, choices, "EF Core startup project", function(startup)
      require("mohsen.utils.tasks").migrations("ef", project, startup)
    end)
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
  local projects = current_projects()
  if #projects == 0 then
    return vim.notify("No project above this file", vim.log.levels.WARN)
  end
  local function manage(project)
    if not project then
      return
    end
    vim.ui.select(
      { "list", "add", "remove" },
      { prompt = "NuGet: " .. vim.fn.fnamemodify(project, ":.") },
      function(action)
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
      end
    )
  end
  if #projects == 1 then
    return manage(projects[1])
  end
  vim.ui.select(projects, { prompt = "NuGet target", format_item = vim.fs.basename }, manage)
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
      _project_root = cwd,
      env = env,
      console = "integratedTerminal",
      args = require("dap.utils").splitstr(profile.commandLineArgs or ""),
    })
  end)
end

return M
