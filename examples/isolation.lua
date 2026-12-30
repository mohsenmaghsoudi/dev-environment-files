-- Run in a fresh headless Neovim. Only temporary files and synthetic values are used.
assert(#vim.api.nvim_list_uis() == 0, "Use a separate headless Neovim")

local env = require("mohsen.utils.env")

local function write(path, lines)
  vim.fn.mkdir(vim.fs.dirname(path), "p")
  vim.fn.writefile(lines, path)
end
local function open(path)
  vim.cmd.edit(vim.fn.fnameescape(path))
end
local function press(key)
  vim.api.nvim_feedkeys(" " .. key, "mx", false)
end

local function projects()
  local tmp = vim.fn.tempname()
  local a, b = tmp .. "/a", tmp .. "/b"
  write(a .. "/.env", { "SHOP_LABEL=a", "ONLY_A=private" })
  write(b .. "/.env", { "SHOP_LABEL=b", "ONLY_B=yes", "CLEAR_ME=project" })
  vim.cmd.cd(vim.fn.fnameescape(a))
  return a, b
end

local function check_neotest()
  local a, b = projects()
  vim.fn.mkdir(a .. "/.venv/bin", "p")
  assert(vim.uv.fs_symlink(vim.fn.exepath("python3"), a .. "/.venv/bin/python"))
  vim.fn.mkdir(b .. "/.git", "p")
  local path = b .. "/tests/test_app.py"
  write(path, { "def test_ok(): pass" })
  open(path)
  press("oe")
  local adapter = vim.iter(require("neotest.config").adapters):find(function(item)
    return item.name == "neotest-python"
  end)
  assert(adapter, "Missing Python test adapter")
  local tree = {
    data = function()
      return { path = path, id = path, type = "file" }
    end,
  }
  local done, failure
  require("nio").run(function()
    local spec = adapter.build_spec({ tree = tree })
    assert(spec.cwd == b and spec.env.SHOP_LABEL == "b", "Neotest lost the Git project's environment")
    assert(
      spec.command[1] == require("mohsen.utils.python").executable(b),
      "Neotest used the working directory's Python"
    )
    spec.context.stop_stream()
    local debug = adapter.build_spec({ tree = tree, strategy = "dap" })
    local launch = env.debug_config(debug.strategy)
    debug.context.stop_stream()
    assert(launch.python[1] == spec.command[1] and launch.cwd == b, "Test debugger used another project")
    assert(launch.env.SHOP_LABEL == "b" and not launch.env.ONLY_A, "Test debugger lost B's environment")
  end, function(ok, err)
    done = true
    if not ok then
      failure = err
    end
  end)
  assert(
    vim.wait(5000, function()
      return done
    end),
    "Neotest timed out"
  )
  assert(not failure, failure)
  print("A Python test without a manifest uses its own Git project")
end

-- Capture one fully enriched launch request without starting a server.
local function capture(action)
  local dap = require("dap")
  local original = dap.launch
  local captured
  dap.launch = function(_, config)
    captured = config
  end
  action()
  local ready = vim.wait(3000, function()
    return captured ~= nil
  end)
  dap.launch = original
  assert(ready, "Missing launch request")
  return captured
end

local function python_projects()
  local a, b = projects()
  for _, dir in ipairs({ a, b }) do
    write(dir .. "/pyproject.toml", {})
    write(dir .. "/test_app.py", { "class TestApp:", "    def test_label(self):", "        assert True" })
  end
  open(a .. "/test_app.py")
  press("oe")
  open(b .. "/test_app.py")
  press("oe")
  vim.api.nvim_win_set_cursor(0, { 3, 8 })
  return a, b
end

local function check_python_shortcuts()
  local _, b = python_projects()
  local dap = require("dap")
  for _, key in ipairs({ "Pm", "Pc" }) do
    local launch = capture(function()
      press(key)
    end)
    assert(launch.env.SHOP_LABEL == "b" and not launch.env.ONLY_A, key .. " used the wrong environment")
    assert(launch.cwd == b and launch.module == "pytest")
  end
  local doctest = vim.iter(dap.configurations.python):find(function(cfg)
    return cfg.module == "doctest"
  end)
  local launch = capture(function()
    dap.run(assert(doctest))
  end)
  assert(launch.env.SHOP_LABEL == "b" and not launch.env.ONLY_A, "doctest used the wrong environment")
  print("Python method, class and doctest use the source project")
end

local function check_python_env()
  local a, b = python_projects()
  local dap = require("dap")
  write(b .. "/debug.env", { "SHOP_LABEL=profile", "ONLY_PROFILE=ok", "CLEAR_ME=" })
  local profile = {
    name = "Worker",
    type = "python",
    request = "launch",
    program = "../b/test_app.py",
    cwd = a,
    envFile = b .. "/debug.env",
    env = { SHOP_LABEL = "explicit" },
  }
  local launch = capture(function()
    dap.run(profile)
  end)
  assert(launch.env.SHOP_LABEL == "explicit", "envFile overrode explicit launch variables")
  assert(launch.env.CLEAR_ME == "", "An explicit empty value did not clear the project value")
  assert(launch.env.ONLY_PROFILE == "ok" and launch.env.ONLY_B == "yes" and not launch.env.ONLY_A)
  write(a .. "/debug.env", { "ONLY_PROFILE=from_a" })
  local function check_relative_file(cwd, expected_dir, expected)
    local request = vim.deepcopy(profile)
    request.envFile = "debug.env"
    request.cwd = cwd
    request.program = b .. "/test_app.py"
    local result = capture(function()
      dap.run(request)
    end)
    assert(result.cwd == expected_dir, "debugpy must launch in the envFile base directory")
    assert(result.env.ONLY_PROFILE == expected, "Relative envFile ignored the launch directory")
    assert(result.env.ONLY_B == "yes" and not result.env.ONLY_A, "Program lost its own project environment")
  end
  check_relative_file(nil, a, "from_a")
  check_relative_file(a, a, "from_a")
  check_relative_file("../b", b, "ok")
  local module = capture(function()
    dap.run({ name = "Module", type = "python", request = "launch", module = "test_app", envFile = "debug.env" })
  end)
  assert(module.cwd == b and module.env.ONLY_PROFILE == "ok", "Module envFile ignored the assigned project cwd")
  print("Relative Python envFile follows the effective launch directory")
  press("oe")
  launch = capture(function()
    dap.run(profile)
  end)
  assert(launch.env.SHOP_LABEL == "explicit" and not launch.env.ONLY_B and not launch.env.ONLY_A)
  assert(not profile.env.ONLY_PROFILE and profile.envFile, "Original profile changed")
  print("Explicit launch variables win and disabled project values are absent")
end

local function check_interpreters()
  local a, b = python_projects()
  local before = { vim.env.PATH, vim.env.VIRTUAL_ENV, vim.env.CONDA_PREFIX }
  local interpreter = b .. "/custom/bin/python"
  vim.fn.mkdir(vim.fs.dirname(interpreter), "p")
  assert(vim.uv.fs_symlink(vim.fn.exepath("python3"), interpreter))
  local selector = require("venv-selector.venv")
  assert(selector.activate_for_buffer(interpreter, "venv", vim.api.nvim_get_current_buf(), { save_cache = false }))
  assert(
    vim.deep_equal(before, { vim.env.PATH, vim.env.VIRTUAL_ENV, vim.env.CONDA_PREFIX }),
    "Venv changed global environment"
  )
  local python = require("mohsen.utils.python")
  assert(python.executable(b) == interpreter and python.executable(a) ~= interpreter, "Venv selection leaked")
  local selecting_buf = vim.api.nvim_get_current_buf()
  write(b .. "/other.py", {})
  open(b .. "/other.py")
  vim.api.nvim_buf_delete(selecting_buf, { force = true })
  local other = a .. "/custom/bin/python"
  vim.fn.mkdir(vim.fs.dirname(other), "p")
  assert(vim.uv.fs_symlink(vim.fn.exepath("python3"), other))
  open(a .. "/test_app.py")
  assert(selector.activate_for_buffer(other, "venv", vim.api.nvim_get_current_buf(), { save_cache = false }))
  local launch = capture(function()
    require("dap").run({ name = "Worker", type = "python", request = "launch", cwd = a, program = "../b/test_app.py" })
  end)
  assert(launch.pythonPath == interpreter, "A background launch lost B's selected interpreter")
  assert(python.executable(a) == other and python.executable(b) == interpreter)
  print("Each project keeps its interpreter without changing the global environment")
end

local function check_dotnet()
  local a, b = projects()
  open(a .. "/app.txt")
  press("oe")
  open(b .. "/worker.txt")
  write(a .. "/App.csproj", { "<Project />" })
  write(b .. "/Worker.csproj", { "<Project />" })
  write(b .. "/bin/Debug/Worker.dll", {})
  local dll = { type = "coreclr", request = "launch", cwd = a, program = "../b/bin/Debug/Worker.dll" }
  assert(not env.debug_config(dll).env, "Disabled DLL project inherited the working directory's values")
  press("oe")
  assert(env.debug_config(dll).env.SHOP_LABEL == "b", "DLL owner should override cwd")
  dll._project_root = a
  assert(env.debug_config(dll).env.SHOP_LABEL == "a", "Explicit launch profile lost its owner")
  print(".NET uses the DLL owner or the explicit launch profile")
end

local function check_go()
  local a, b = projects()
  write(a .. "/go.mod", { "module a" })
  write(b .. "/main.go", { "package main", "func main() {}" })
  open(a .. "/app.txt")
  press("oe")
  open(b .. "/main.go")
  press("oe")
  local go = { type = "go", request = "launch", cwd = a, program = "../b/main.go" }
  assert(env.debug_config(go).env.SHOP_LABEL == "b", "Standalone Go used cwd")
  press("oe")
  assert(not env.debug_config(go).env, "Disabled Go file inherited cwd")
  print("Standalone Go files use their own directory")
end

local function check_nested()
  local a = projects()
  open(a .. "/app.txt")
  press("oe")
  write(a .. "/nested/package.json", { "{}" })
  write(a .. "/nested/src/main.txt", {})
  open(a .. "/nested/src/main.txt")
  assert(env.root() == a .. "/nested" and not env.values(env.root()), "Nested package inherited parent .env")
  print("Nested packages use their own root even without a .env")
end

local function verify()
  local matches, report = require("mohsen.utils.plugin_lock").check()
  assert(matches, report)
  print(report)
  check_python_shortcuts()
  check_python_env()
  check_interpreters()
  check_dotnet()
  check_go()
  check_nested()
  check_neotest()
end

local ok, err = xpcall(verify, debug.traceback)
if not ok then
  print(err)
  vim.cmd("cquit 1")
end
print("Project isolation checks passed")
vim.cmd("qa!")
