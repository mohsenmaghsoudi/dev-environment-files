-- Run in a fresh headless Neovim. Only temporary files and synthetic values are used.
assert(#vim.api.nvim_list_uis() == 0, "Use a separate headless Neovim")

local function verify()
  local matches, report = require("mohsen.utils.plugin_lock").check()
  assert(matches, report)
  print(report)
  local tmp = vim.fn.tempname()
  local a, b = tmp .. "/a", tmp .. "/b"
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
  for _, dir in ipairs({ a, b }) do
    write(dir .. "/pyproject.toml", {})
    write(dir .. "/test_app.py", { "class TestApp:", "    def test_label(self):", "        assert True" })
  end
  write(a .. "/.env", { "SHOP_LABEL=a", "ONLY_A=private" })
  write(b .. "/.env", { "SHOP_LABEL=b", "ONLY_B=yes", "CLEAR_ME=project" })
  vim.cmd.cd(vim.fn.fnameescape(a))
  open(a .. "/test_app.py")
  press("oe")
  open(b .. "/test_app.py")
  press("oe")
  vim.api.nvim_win_set_cursor(0, { 3, 8 })

  -- Capture the fully enriched request at the process boundary, after dap-python.
  local dap = require("dap")
  local captured
  dap.launch = function(_, config)
    captured = config
  end
  local function capture(action)
    captured = nil
    action()
    assert(
      vim.wait(3000, function()
        return captured ~= nil
      end),
      "Missing launch request"
    )
    return captured
  end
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
  launch = capture(function()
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
  launch = capture(function()
    dap.run(profile)
  end)
  assert(launch.pythonPath == interpreter, "A background launch lost B's selected interpreter")
  assert(python.executable(a) == other and python.executable(b) == interpreter)
  open(b .. "/test_app.py")
  print("Each project keeps its interpreter without changing the global environment")

  local env = require("mohsen.utils.env")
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

  write(a .. "/go.mod", { "module a" })
  write(b .. "/main.go", { "package main", "func main() {}" })
  local go = { type = "go", request = "launch", cwd = a, program = "../b/main.go" }
  assert(env.debug_config(go).env.SHOP_LABEL == "b", "Standalone Go used cwd")
  press("oe")
  assert(not env.debug_config(go).env, "Disabled Go file inherited cwd")
  print("Standalone Go files use their own directory")

  write(a .. "/nested/package.json", { "{}" })
  write(a .. "/nested/src/main.txt", {})
  open(a .. "/nested/src/main.txt")
  assert(env.root() == a .. "/nested" and not env.values(env.root()), "Nested package inherited parent .env")
  print("Nested packages use their own root even without a .env")
end

local ok, err = xpcall(verify, debug.traceback)
if not ok then
  print(err)
  vim.cmd("cquit 1")
end
print("Project isolation checks passed")
vim.cmd("qa!")
