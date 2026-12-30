-- nvim --clean -i NONE -n -l tests/plugin_lock.lua
-- Use the installed Lazy with two revisions of a local fixture. No network.
local fn = vim.fn
local tmp = fn.tempname()
local lazy = fn.stdpath("data") .. "/lazy/lazy.nvim"
vim.opt.rtp:prepend(lazy)
vim.opt.rtp:prepend(fn.getcwd())
for _, key in ipairs({ "CONFIG", "DATA", "CACHE", "STATE" }) do
  vim.env["XDG_" .. key .. "_HOME"] = tmp .. "/" .. key
end
vim.env.GIT_ALLOW_PROTOCOL = "file"
vim.go.loadplugins = true
local root = fn.stdpath("data") .. "/lazy"
local config = fn.stdpath("config")
assert(vim.startswith(config, tmp) and vim.startswith(root, tmp))
fn.mkdir(config, "p")
fn.mkdir(root .. "/obsolete", "p")
local origin = tmp .. "/fixture"
local function git(...)
  local result = vim
    .system({
      "git",
      "-c",
      "user.name=Fixture",
      "-c",
      "user.email=fixture@example.invalid",
      "-c",
      "commit.gpgsign=false",
      "-c",
      "core.hooksPath=/dev/null",
      ...,
    }, { text = true })
    :wait()
  assert(result.code == 0, result.stderr)
  return vim.trim(result.stdout)
end

git("init", "--initial-branch=main", origin)
local function revision(label)
  git("-C", origin, "commit", "--allow-empty", "-m", label)
  return git("-C", origin, "rev-parse", "HEAD")
end
local pinned = revision("pinned")
local newer = revision("newer")
git("clone", origin, root .. "/existing")
git("clone", "--bare", origin, tmp .. "/other.git")
local lockfile = config .. "/lazy-lock.json"
local entry = { branch = "main", commit = pinned }
local source = { vim.json.encode({ existing = entry, missing = entry }) }
fn.writefile(source, lockfile)
local lock = require("mohsen.utils.plugin_lock")
-- Skip unrelated help tag writes to the user's installed Lazy checkout.
package.loaded["lazy.help"] = { update = function() end }
local reports = {}
local notify = vim.notify
vim.notify = function(msg)
  table.insert(reports, tostring(msg))
end
lock.setup({
  { name = "existing", url = origin, lazy = true },
  { name = "missing", url = tmp .. "/other.git", lazy = true },
}, {
  root = root,
  install = { missing = true, colorscheme = { "default" } },
  git = { filter = false },
  local_spec = false,
  rocks = { enabled = false },
  pkg = { enabled = false },
  readme = { enabled = false },
  change_detection = { enabled = false },
})
vim.notify = notify

assert(git("-C", root .. "/missing", "rev-parse", "HEAD") == pinned)
assert(git("-C", root .. "/existing", "rev-parse", "HEAD") == newer)
assert(vim.deep_equal(source, fn.readfile(lockfile)), "Startup rewrote the lockfile")
local cfg = require("lazy.core.config")
local cache = require("lazy.manage.lock")
assert(cfg.options.lockfile == lockfile and cache.get(cfg.plugins.existing).commit == pinned)
local ok, report = lock.check()
assert(not ok and report:find("existing differs") and report:find("obsolete is installed"), report)
assert(table.concat(reports):find("existing differs"), "Startup did not report drift")
assert(fn.isdirectory(root .. "/obsolete") == 1, "The check removed a plugin")

-- The manual update path still writes to the fixture's real lockfile.
cache.update()
assert(vim.json.decode(table.concat(fn.readfile(lockfile))).existing.commit == newer)
local matches, remaining = lock.check()
assert(not matches and remaining:find("obsolete is installed") and not remaining:find("existing differs"))
print("Automatic install preserved pins, reported drift and detected obsolete plugins")

-- Simulate pulling new pins twice without restarting or running :PluginCheck.
for _, commit in ipairs({ newer, pinned }) do
  entry.commit = commit
  fn.writefile({ vim.json.encode({ existing = entry, missing = entry }) }, lockfile)
  require("lazy").restore({ wait = true, show = false })
  local saved = vim.json.decode(table.concat(fn.readfile(lockfile)))
  for _, name in ipairs({ "existing", "missing" }) do
    assert(git("-C", root .. "/" .. name, "rev-parse", "HEAD") == commit, "Restore used stale pins for " .. name)
    assert(saved[name].commit == commit, "Restore overwrote pulled pins for " .. name)
  end
end
print("Restore follows lockfile changes in the same Neovim session")
