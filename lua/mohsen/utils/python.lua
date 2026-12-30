local M = {}
local system_python = vim.fn.exepath("python3")
local initial_env = vim.env.VIRTUAL_ENV or vim.env.CONDA_PREFIX

-- One equal-priority set so a nested virtualenv beats a parent manifest.
local markers = {
  "pyrightconfig.json",
  "pyproject.toml",
  "setup.py",
  "setup.cfg",
  "requirements.txt",
  "Pipfile",
  "pytest.ini",
  "mypy.ini",
  ".venv",
  "venv",
}

function M.project_root(source)
  return vim.fs.root(source or 0, { markers })
end

function M.root(source)
  source = source or 0
  local path = type(source) == "string" and source or vim.api.nvim_buf_get_name(source)
  return M.project_root(source)
    or vim.fs.root(source, ".git")
    or (path ~= "" and (vim.fn.isdirectory(path) == 1 and path or vim.fs.dirname(path)))
    or vim.fn.getcwd()
end

-- A background test can target a different project from the active picker.
-- Track deactivation while the selecting buffer exists. On wipe, keep the
-- project's last usable path so other buffers and background runs retain it.
local selections = {}
function M.remember_selection(path, buf)
  if buf and vim.api.nvim_buf_is_valid(buf) then
    local root = M.root(buf)
    if path and (not selections[root] or selections[root].buf ~= buf) then
      vim.api.nvim_create_autocmd("BufWipeout", {
        buffer = buf,
        once = true,
        callback = function()
          local current = selections[root]
          if current and current.buf == buf then
            current.path = vim.b[buf].venv_selector_last_python
            current.buf = nil
          end
        end,
      })
    end
    selections[root] = path and { buf = buf } or nil
  end
end

function M.local_python(root)
  for _, dir in ipairs({ ".venv", "venv" }) do
    local path = vim.fs.joinpath(root, dir, "bin/python")
    if vim.fn.executable(path) == 1 then
      return path
    end
  end
end

function M.project_python(root)
  root = root or M.root()
  if package.loaded["venv-selector"] then
    local active = require("venv-selector.venv").active_project_root()
    if active == root then
      local selected = require("venv-selector").python()
      if selected and vim.fn.executable(selected) == 1 then
        return selected
      end
    end
  end
  local selected = selections[root]
  if selected then
    local buf, path = selected.buf, selected.path
    if buf and vim.api.nvim_buf_is_valid(buf) and M.root(buf) == root then
      path = vim.b[buf].venv_selector_last_python
    end
    if path and vim.fn.executable(path) == 1 then
      return path
    end
  end
  local path = M.local_python(root)
  if path then
    return path
  end
  if initial_env and vim.fn.executable(initial_env .. "/bin/python") == 1 then
    return initial_env .. "/bin/python"
  end
end

function M.executable(root)
  return M.project_python(root) or (system_python ~= "" and system_python or "python3")
end

function M.run(args)
  local cmd = vim.list_extend({ M.executable() }, args)
  local cwd = M.root()
  vim.cmd("botright 15new")
  vim.b.backend_root = cwd
  vim.fn.jobstart(cmd, { term = true, cwd = cwd, env = require("mohsen.utils.env").values(cwd) })
  vim.cmd.startinsert()
end

-- Remember the import target per project for this Neovim session.
local targets = {}
function M.server_args(module, debug)
  local key = M.root() .. ":" .. module
  local flask = module == "flask"
  local target = vim.fn.input(module .. " app: ", targets[key] or (flask and "app" or "main:app"))
  target = vim.trim(target)
  if target == "" then
    return require("dap").ABORT
  end
  targets[key] = target
  if flask then
    if debug then
      return { "--app", target, "run", "--no-reload", "--no-debugger" }
    end
    return { "--app", target, "run", "--reload" }
  end
  return debug and { target } or { target, "--reload" }
end

function M.server(module)
  vim.cmd.update()
  local args = M.server_args(module, false)
  if args == require("dap").ABORT then
    return
  end
  local cmd = vim.list_extend({ M.executable(), "-m", module }, args)
  require("mohsen.utils.tasks").start(cmd, M.root())
end

function M.debug_configs(dap)
  for _, module in ipairs({ "flask", "uvicorn" }) do
    table.insert(dap.configurations.python, {
      type = "python",
      request = "launch",
      name = module == "flask" and "Flask" or "FastAPI (Uvicorn)",
      module = module,
      pythonPath = function()
        return M.executable()
      end,
      cwd = function()
        return M.root()
      end,
      args = function()
        return M.server_args(module, true)
      end,
      jinja = true,
      justMyCode = false,
    })
  end
end

return M
