local M = {}
local path = vim.fn.stdpath("config") .. "/lazy-lock.json"

local function read_lock()
  local ok, lock = pcall(function()
    return vim.json.decode(table.concat(vim.fn.readfile(path), "\n"))
  end)
  assert(ok and type(lock) == "table" and not vim.islist(lock), "Missing or invalid " .. path)
  return lock
end

function M.bootstrap(dir)
  if vim.uv.fs_stat(dir) then
    return
  end
  local entry = read_lock()["lazy.nvim"]
  local commit = type(entry) == "table" and entry.commit
  assert(type(commit) == "string" and #commit == 40 and commit:match("^%x+$"), "Invalid lazy.nvim lock entry")

  -- Publish the checkout only after Git has resolved the exact locked commit.
  vim.fn.mkdir(vim.fs.dirname(dir), "p")
  local tmp = assert(vim.uv.fs_mkdtemp(dir .. ".bootstrap-XXXXXX"))
  local function git(args)
    local output = vim.fn.system(vim.list_extend({ "git" }, args))
    if vim.v.shell_error ~= 0 then
      vim.fn.delete(tmp, "rf")
      error("Could not install locked lazy.nvim\n" .. output)
    end
  end
  git({ "clone", "--filter=blob:none", "--no-checkout", "https://github.com/folke/lazy.nvim.git", tmp })
  git({ "-C", tmp, "checkout", "--detach", commit })
  local ok, err = vim.uv.fs_rename(tmp, dir)
  if not ok then
    vim.fn.delete(tmp, "rf")
    assert(vim.uv.fs_stat(dir), err)
  end
end

-- Lazy's synchronous startup installer regenerates the entire lockfile after
-- each pass. Give each pass a fresh copy, including when a new dependency
-- triggers a second install. Manual Lazy commands keep their normal behavior.
function M.setup(spec, opts)
  local original, temporary
  local function reload_lock()
    local cache = package.loaded["lazy.manage.lock"]
    if cache then
      cache._loaded = false
      cache.load()
    end
  end
  local function use_lock(file)
    require("lazy.core.config").options.lockfile = file
    reload_lock()
  end

  local event = vim.api.nvim_create_autocmd("User", {
    pattern = "LazyInstallPre",
    callback = function()
      original = original or require("lazy.core.config").options.lockfile
      temporary = temporary or vim.fn.tempname()
      assert(vim.uv.fs_copyfile(original, temporary))
      use_lock(temporary)
    end,
  })
  local ok, err = xpcall(require("lazy").setup, debug.traceback, spec, opts)
  vim.api.nvim_del_autocmd(event)
  if temporary then
    use_lock(original)
    vim.fn.delete(temporary)
  end
  if not ok then
    error(err)
  end
  -- Git may replace the file while this session is open. Refresh before
  -- Lazy chooses checkout revisions and writes the result back to disk.
  vim.api.nvim_create_autocmd("User", {
    pattern = "LazyRestorePre",
    callback = reload_lock,
  })
  if temporary then
    local matches, report = M.check()
    if not matches then
      vim.notify(report, vim.log.levels.WARN)
    end
  end
end

-- Read from disk each time so pulling a lockfile works in a running editor.
function M.check()
  local lock = read_lock()
  local config = require("lazy.core.config")
  local git = require("lazy.manage.git")
  local issues, count = {}, 0
  for name, plugin in pairs(config.plugins) do
    if not plugin._.is_local then
      count = count + 1
      local entry = lock[name]
      local info = git.info(plugin.dir)
      if type(entry) ~= "table" or type(entry.commit) ~= "string" then
        table.insert(issues, name .. " has no locked commit")
      elseif not info or not info.commit then
        table.insert(issues, name .. " is missing")
      elseif info.commit ~= entry.commit then
        table.insert(issues, name .. " differs from the lockfile")
      end
      lock[name] = nil
    end
  end
  for _, plugin in ipairs(config.to_clean or {}) do
    table.insert(issues, plugin.name .. " is installed but unused (inspect in :Lazy)")
    lock[plugin.name] = nil
  end
  for name in pairs(lock) do
    if not config.spec.disabled[name] and not config.spec.ignore_installed[name] then
      table.insert(issues, name .. " is only in the lockfile")
    end
  end
  table.sort(issues)
  return #issues == 0,
    #issues == 0 and ("%d plugins match lazy-lock.json"):format(count)
      or table.concat(issues, "\n") .. "\nReview lazy-lock.json and use :Lazy restore for changed versions."
end

return M
