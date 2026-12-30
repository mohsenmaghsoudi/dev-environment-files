-- Run with the configured plugins in a fresh headless instance from the repo root.
assert(#vim.api.nvim_list_uis() == 0, "Use a separate headless Neovim")
local function verify()
  local repo = vim.fn.getcwd()
  local tmp = vim.fn.tempname()
  local function write(name, lines)
    local file = tmp .. "/" .. name
    vim.fn.mkdir(vim.fs.dirname(file), "p")
    vim.fn.writefile(lines, file)
  end
  local function open(name)
    vim.cmd.edit(vim.fn.fnameescape(tmp .. "/" .. name))
  end
  local function press(key)
    vim.api.nvim_feedkeys(" " .. key, "mx", false)
  end

  -- A parent manifest used to hide backend/.venv from Pyright.
  write("repo/pyproject.toml", { "[tool.pyright]" })
  write("repo/backend/app/main.py", { "import sample" })
  local root = tmp .. "/repo/backend"
  vim.fn.mkdir(root .. "/.venv/bin", "p")
  assert(vim.uv.fs_symlink(vim.fn.exepath("python3"), root .. "/.venv/bin/python"))
  local python = require("mohsen.utils.python")
  local file = root .. "/app/main.py"
  assert(python.root(file) == root)
  local cfg = dofile(repo .. "/after/lsp/pyright.lua")
  cfg.root_dir(vim.fn.bufadd(file), function(dir)
    cfg.root_dir = dir
  end)
  cfg.before_init({}, cfg)
  assert(cfg.root_dir == root and cfg.settings.python.pythonPath == root .. "/.venv/bin/python")
  cfg.settings.python.pythonPath = "explicit"
  cfg.before_init({}, cfg)
  assert(cfg.settings.python.pythonPath == "explicit")

  write("repo/backend/.env", { "SHOP_LABEL=workshop", "KEEP=from_file", "LITERAL=${workspaceFolder}" })
  open("repo/backend/app/main.py")
  local env = require("mohsen.utils.env")
  local debug = { type = "python", request = "launch", cwd = root, env = { KEEP = "explicit" } }
  assert(env.debug_config(debug).env.SHOP_LABEL == nil)
  press("oe")
  local launch = env.debug_config(debug)
  assert(launch.env.SHOP_LABEL == "workshop" and launch.env.KEEP == "explicit")
  assert(debug.env.SHOP_LABEL == nil)
  debug.request = "attach"
  assert(env.debug_config(debug).env.SHOP_LABEL == nil)
  debug.request = "launch"

  -- Inspect a real dap.run after variable expansion without starting a server.
  write("other/pyproject.toml", {})
  write("other/main.py", {})
  write("other/.env", { "SHOP_LABEL=other", "OTHER_ONLY=yes" })
  open("other/main.py")
  press("oe")
  local dap = require("dap")
  local original = dap.adapters.python
  local captured
  dap.adapters.python = function(resolve)
    resolve({
      type = "executable",
      enrich_config = function(config)
        captured = config
      end,
    })
  end
  local function check_launch(cwd, program)
    captured = nil
    dap.run({
      name = "Environment test",
      type = "python",
      request = "launch",
      cwd = cwd,
      program = program,
      env = { KEEP = "explicit" },
    })
    assert(vim.wait(3000, function()
      return captured ~= nil
    end))
    assert(captured.env.SHOP_LABEL == "workshop" and captured.env.OTHER_ONLY == nil)
    assert(captured.env.LITERAL == "${workspaceFolder}" and captured.env.KEEP == "explicit")
  end
  check_launch(function()
    return root
  end)
  check_launch("${fileDirname}/../repo/backend")
  check_launch(root, "app/main.py")
  check_launch(tmp .. "/repo", "backend/app/main.py")
  vim.cmd.cd(vim.fn.fnameescape(root))
  check_launch(nil, "app/main.py")
  vim.cmd.cd(vim.fn.fnameescape(repo))
  dap.adapters.python = original
  press("oe")
  open("repo/backend/app/main.py")
  press("oe")
  assert(env.debug_config(debug).env.SHOP_LABEL == nil)
  assert(env.debug_config(launch).env.SHOP_LABEL == nil)
  assert(env.debug_config(launch).env.KEEP == "explicit")

  -- Capture commands without installing NuGet packages or applying migrations.
  local tasks = require("mohsen.utils.tasks")
  local start = tasks.start
  local select = vim.ui.select
  local cmd, task_cwd
  tasks.start = function(argv, cwd)
    cmd, task_cwd = argv, cwd
  end
  write("solution/App.slnx", { "<Solution />" })
  write("solution/App/App.csproj", { "<Project />" })
  write("solution/Tests/Tests.csproj", { "<Project />" })
  write("solution/Tests/Test.cs", { "class Test {}" })
  open("solution/Tests/Test.cs")
  local app = tmp .. "/solution/App/App.csproj"
  local tests = tmp .. "/solution/Tests/Tests.csproj"
  local startup = app
  vim.ui.select = function(items, opts, cb)
    if opts.prompt == "Startup project" then
      return cb(app)
    end
    if opts.prompt == "EF Core target project" then
      return cb(tests)
    end
    if opts.prompt == "EF Core startup project" then
      assert(items[1] == app)
      return cb(startup)
    end
    if opts.prompt:match("^NuGet:") then
      assert(opts.prompt:find("Tests.csproj", 1, true))
    end
    cb(items[1])
  end
  press("Cp")
  press("Cn")
  assert(vim.deep_equal(cmd, { "dotnet", "list", tests, "package" }))
  local function check_ef(project)
    startup = project
    press("CM")
    assert(
      vim.deep_equal(
        cmd,
        { "dotnet", "ef", "migrations", "list", "--project", tests, "--startup-project", startup }
      )
    )
    assert(task_cwd == vim.fs.dirname(startup))
  end
  check_ef(app)
  write("solution/Tests/Other.csproj", { "<Project />" })
  check_ef(tmp .. "/solution/Tests/Other.csproj")
  startup, cmd = nil, nil
  press("CM")
  assert(cmd == nil)
  press("Cr")
  assert(vim.deep_equal(cmd, { "dotnet", "run", "--project", app }))

  -- The VSTest adapter reuses a client. A run must not change its settings.
  write("solution/App/.env", { "KEEP=from_file", "SHOP_LABEL=a&b" })
  write("solution/Tests/local.runsettings", {
    "<RunSettings><RunConfiguration><EnvironmentVariables>",
    "<KEEP>explicit</KEEP></EnvironmentVariables></RunConfiguration></RunSettings>",
  })
  local settings = tmp .. "/solution/Tests/local.runsettings"
  local client = {
    project = { proj_dir = vim.fs.dirname(tests) },
    sub_client = { test_runner = {}, settings = settings },
    run_tests = function(self)
      return self.sub_client.settings
    end,
    debug_tests = function(self)
      return self.sub_client.settings
    end,
  }
  local adapter = require("mohsen.utils.test_env").vstest({
    build_spec = function(args)
      return { strategy = args.strategy, context = { client_id_map = { [client] = { "test" } } } }
    end,
    results = function()
      return {}
    end,
  })
  local function check_settings(enabled)
    local done, failure
    require("nio").run(function()
      local spec = adapter.build_spec({})
      assert(#spec.context.settings_files == 0, "Settings written before VSTest dispatch")
      local path = next(spec.context.client_id_map):run_tests()
      assert(client.sub_client.settings == settings)
      if enabled then
        assert(path ~= settings and vim.fn.getfperm(path) == "rw-------")
        local xml = table.concat(vim.fn.readfile(path))
        assert(xml:find("<KEEP>explicit</KEEP>") and not xml:find("from_file"))
        assert(xml:find("<SHOP_LABEL>a&amp;b</SHOP_LABEL>"))
      else
        assert(path == settings)
      end
      adapter.results(spec, {})
      assert(vim.fn.filereadable(path) == (enabled and 0 or 1))
      if enabled then
        for _, step in ipairs({ "start", "result", "stop", "cancel" }) do
          local function fail()
            error("simulated failure")
          end
          local file
          local function strategy(spec)
            file = next(spec.context.client_id_map):debug_tests()
            assert(file ~= settings and vim.fn.filereadable(file) == 1)
            if step == "start" then
              fail()
            end
            return { result = fail, stop = step == "cancel" and function() end or fail }
          end
          local run = adapter.build_spec({ strategy = strategy })
          local ok, err = pcall(function()
            local process = run.strategy(run)
            if step == "result" then
              process.result()
            else
              process.stop()
            end
          end)
          assert(ok == (step == "cancel"))
          assert(ok or tostring(err):find("simulated failure"))
          assert(vim.fn.filereadable(file) == 0, step)
        end

        -- A background failure may leave the result future unresolved.
        local nio = require("nio")
        local previous = vim.g.neotest_vstest
        vim.g.neotest_vstest = { timeout_ms = 80 }
        local future = nio.control.future()
        local run = adapter.build_spec({
          strategy = function(spec)
            nio.sleep(150) -- A slow build must not consume the settings timeout.
            assert(#spec.context.settings_files == 0)
            local file = next(spec.context.client_id_map):run_tests()
            assert(vim.fn.filereadable(file) == 1)
            nio.sleep(180) -- The strategy can hang before returning a process.
            assert(not vim.uv.fs_stat(file), "Settings retained during stalled dispatch")
            return {
              result = future.wait,
              stop = function()
                error("unexpected cancellation")
              end,
            }
          end,
        })
        local process = run.strategy(run)
        vim.g.neotest_vstest = previous
        local file = run.context.settings_files[1]
        local completed
        nio.run(function()
          completed = process.result()
        end)
        nio.sleep(240)
        assert(not completed and not vim.uv.fs_stat(file), "settings retained during a timeout")
        future.set(42)
        nio.sleep(30)
        assert(completed == 42, "cleanup interrupted a long test")
      end
    end, function(ok, err)
      done = true
      if not ok then
        failure = err
      end
    end)
    assert(vim.wait(10000, function()
      return done
    end))
    assert(not failure, failure)
  end
  press("oe")
  check_settings(true)
  press("oe")
  check_settings(false)

  -- Compile and run the selected Go commands, including a change of package.
  -- Keep Go's VCS stamping inside the fixture even if a parent has a .git marker.
  local git = vim.system({ "git", "init", "--quiet", tmp }, { text = true }):wait()
  assert(git.code == 0, git.stderr)
  local task
  tasks.start = function(...)
    task = start(...)
    return task
  end
  for _, name in ipairs({ "go.mod", "cmd/api/main.go", "cmd/worker/main.go" }) do
    write("multi/" .. name, vim.fn.readfile(repo .. "/examples/go-multi/" .. name))
  end
  write("multi/.env", { "SHOP_LABEL=workshop" })
  open("multi/cmd/api/main.go")
  local win = vim.api.nvim_get_current_win()
  local choice = "./cmd/worker"
  vim.ui.select = function(items, _, cb)
    assert(vim.deep_equal(items, { "./cmd/api", "./cmd/worker" }))
    cb(choice)
    choice = nil
  end
  local function run(key, expected)
    task = nil
    press(key)
    assert(vim.wait(30000, function()
      return task and task:is_complete()
    end))
    local output = table.concat(vim.api.nvim_buf_get_lines(task:get_bufnr(), 0, -1, false), " ")
    assert(task.exit_code == 0 and output:find(expected, 1, true), output)
    vim.api.nvim_set_current_win(win)
  end
  press("oe")
  run("Gr", "worker workshop")
  run("Gb", "")
  assert(vim.fn.executable(tmp .. "/multi/bin/worker") == 1)
  choice = "./cmd/api"
  press("Gp")
  assert(vim.wait(5000, function()
    return choice == nil
  end))
  run("Gr", "api workshop")
  vim.ui.select = select
  -- The implicit Go output name would collide with the source directory.
  write("flat/go.mod", vim.fn.readfile(repo .. "/examples/go-multi/go.mod"))
  write("flat/api/main.go", vim.fn.readfile(repo .. "/examples/go-multi/cmd/api/main.go"))
  open("flat/api/main.go")
  run("Gb", "")
  assert(vim.fn.executable(tmp .. "/flat/bin/api") == 1)
  assert(vim.fn.filereadable(tmp .. "/flat/api/main.go") == 1)
  write("single/go.mod", { "module example.com/single", "", "go 1.24.0" })
  write("single/main.go", { "package main", 'func main(){println("single")}' })
  open("single/main.go")
  run("Gr", "single")
  tasks.start = start
end

local ok, err = xpcall(verify, debug.traceback)
if not ok then
  print(err)
  vim.cmd("cquit 1")
end
print("Backend project checks passed")
vim.cmd("qa!")
