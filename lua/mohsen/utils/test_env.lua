-- Resolve a fresh environment from the test path on every run, including
-- "run last" and watch runs triggered while editing another project.
local env = require("mohsen.utils.env")
local M = {}
local pending = {}

local function remove_settings(path)
  if pending[path] then
    local ok, _, code = vim.uv.fs_unlink(path)
    if ok or code == "ENOENT" then
      if not pending[path]:is_closing() then
        pending[path]:close()
      end
      pending[path] = nil
    end
  end
end

vim.api.nvim_create_autocmd("VimLeavePre", {
  callback = function()
    for path in pairs(pending) do
      remove_settings(path)
    end
  end,
})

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
        -- Python's test runner script lives in the plugin, outside the project.
        spec.strategy.cwd = spec.cwd or root
        spec.strategy._project_root = root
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

  -- The strategy builds the solution before dispatch. Keep secrets off disk
  -- during that build and bound their lifetime even if dispatch never returns.
  local function dispatch(method)
    return function(_, ids)
      require("nio").scheduler()
      local path = vim.fn.tempname()
      local script = vim.api.nvim_get_runtime_file("scripts/vstest_env.py", false)[1]
      local timeout = require("neotest-vstest.config").get_config().timeout_ms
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
      pending[path] = vim.defer_fn(function()
        remove_settings(path)
      end, timeout)
      local sub = setmetatable({ settings = path }, { __index = inner })
      local run = setmetatable({ sub_client = sub }, { __index = client })
      return client[method](run, ids)
    end
  end
  return setmetatable({
    run_tests = dispatch("run_tests"),
    debug_tests = dispatch("debug_tests"),
  }, { __index = client })
end

local function cleanup(paths)
  for _, path in ipairs(paths or {}) do
    remove_settings(path)
  end
end

-- Neotest skips adapter.results when the strategy or its process fails.
-- Preserve the process API and propagate errors after removing our files.
local function guard_strategy(strategy, paths)
  local function guard(fn, finish)
    local function checked(ok, ...)
      if finish or not ok then
        cleanup(paths)
      end
      if not ok then
        error((...), 0)
      end
      return ...
    end
    return function(...)
      return checked(pcall(fn, ...))
    end
  end
  return function(...)
    local process = guard(strategy)(...)
    if not process then
      cleanup(paths)
      return process
    end
    for _, key in ipairs({ "result", "stop", "output_stream" }) do
      if process[key] then
        process[key] = guard(process[key], key ~= "output_stream")
      end
    end
    return process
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
    local clients, configured = {}, false
    ctx.settings_files = {}
    for client, ids in pairs(ctx.client_id_map) do
      local run = test_client(client, ctx.settings_files)
      configured = configured or run ~= client
      clients[run] = ids
    end
    ctx.client_id_map = clients
    if configured and type(spec.strategy) == "function" then
      spec.strategy = guard_strategy(spec.strategy, ctx.settings_files)
    end
    return spec
  end
  adapter.results = function(spec, result)
    cleanup(spec.context.settings_files)
    return results(spec, result)
  end
  return adapter
end

return M
