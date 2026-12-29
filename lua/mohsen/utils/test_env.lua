-- Resolve a fresh environment from the test path on every run, including
-- "run last" and watch runs triggered while editing another project.
local env = require("mohsen.utils.env")
local M = {}

function M.with_env(adapter, resolve)
  local build = adapter.build_spec
  adapter.build_spec = function(args)
    local root = resolve(args.tree:data().path)
    local specs = build(args)
    require("nio").scheduler()
    if not specs then
      return
    end
    for _, spec in ipairs(vim.islist(specs) and specs or { specs }) do
      if adapter.name == "neotest-python" then
        spec.cwd = root
      end
      if type(spec.strategy) == "table" and spec.strategy.request == "launch" then
        -- The DAP listener loads the file once for the target of this launch.
        spec.strategy.cwd = spec.cwd or root
      else
        local values = env.values(root)
        if values then
          spec.env = vim.tbl_extend("force", values, spec.env or {})
        end
      end
    end
    return specs
  end
  return adapter
end

-- VSTest runs in a persistent F# process and ignores Neotest's spec.env.
-- Give the current run its own settings, without changing the cached client.
local function test_client(client, paths)
  local dir = client.project.proj_dir
  local startup = require("mohsen.utils.dotnet").startup(dir)
  local values = env.values(dir) or (startup and env.values(vim.fs.dirname(startup)))
  local inner = client.sub_client
  if not values or not next(values) or not inner.test_runner then
    return client
  end

  local path = vim.fn.tempname()
  local script = vim.api.nvim_get_runtime_file("scripts/vstest_env.py", false)[1]
  local result = vim
    .system({ "python3", "-I", script, inner.settings or "", path }, {
      stdin = vim.json.encode(values),
    })
    :wait(5000)
  if result.code ~= 0 then
    vim.fn.delete(path)
    error("Could not prepare VSTest environment. Check python3 and the project's .runsettings file.")
  end
  table.insert(paths, path)
  local sub = setmetatable({ settings = path }, { __index = inner })
  return setmetatable({ sub_client = sub }, { __index = client })
end

local function cleanup(paths)
  for _, path in ipairs(paths or {}) do
    vim.uv.fs_unlink(path)
  end
end

function M.vstest(adapter)
  local build, results = adapter.build_spec, adapter.results
  adapter.build_spec = function(args)
    local spec = build(args)
    require("nio").scheduler()
    if not spec then
      return
    end
    local ctx = spec.context
    local clients = {}
    ctx.settings_files = {}
    for client, ids in pairs(ctx.client_id_map) do
      local ok, configured = pcall(test_client, client, ctx.settings_files)
      if not ok then
        cleanup(ctx.settings_files)
        error(configured)
      end
      clients[configured] = ids
    end
    ctx.client_id_map = clients
    return spec
  end
  adapter.results = function(spec, result)
    cleanup(spec.context.settings_files)
    return results(spec, result)
  end
  return adapter
end

return M
