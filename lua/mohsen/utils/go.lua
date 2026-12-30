local env = require("mohsen.utils.env")
local M = {}
local selected = {}

function M.root(source)
  source = source or 0
  local path = type(source) == "string" and source or vim.api.nvim_buf_get_name(source)
  return vim.fs.root(source, { { "go.mod", "go.work" } })
    or (path ~= "" and (vim.fn.isdirectory(path) == 1 and path or vim.fs.dirname(path)))
    or vim.fn.getcwd()
end

-- Ask Go to apply build tags and ignore packages from other modules.
local function choose(root, action, callback)
  local cmd = { "go", "list", "-e", "-f", '{{if eq .Name "main"}}{{.Dir}}{{end}}', "./..." }
  vim.system(
    cmd,
    { cwd = root, env = env.values(root), text = true },
    vim.schedule_wrap(function(result)
      if result.code ~= 0 then
        vim.notify(vim.trim(result.stderr or "go list failed"), vim.log.levels.ERROR)
        return
      end
      local packages = {}
      for dir in result.stdout:gmatch("[^\n]+") do
        local rel = vim.fs.relpath(root, dir)
        if rel then
          table.insert(packages, rel == "." and "." or "./" .. rel)
        end
      end
      local function pick(pkg)
        if not pkg then
          return
        end
        selected[root] = pkg
        if callback then
          callback(pkg)
        else
          vim.notify("Go startup package: " .. pkg)
        end
      end
      if #packages == 0 then
        if action == "build" then
          return callback("./...")
        end
        vim.notify("No main package under " .. root, vim.log.levels.WARN)
      elseif #packages == 1 then
        pick(packages[1])
      else
        table.sort(packages)
        vim.ui.select(packages, { prompt = "Go startup package in " .. root }, pick)
      end
    end)
  )
end

function M.select()
  choose(M.root())
end

function M.launch(action)
  local root = M.root()
  local function start(pkg)
    -- A main package such as ./api would otherwise overwrite its directory.
    local cmd = { "go", action }
    if action == "build" and pkg ~= "./..." then
      vim.list_extend(cmd, { "-o", "bin/" })
    end
    table.insert(cmd, pkg)
    require("mohsen.utils.tasks").start(cmd, root)
  end
  local pkg = selected[root]
  if pkg and vim.fn.isdirectory(vim.fs.joinpath(root, pkg)) == 1 then
    start(pkg)
  else
    choose(root, action, start)
  end
end

return M
