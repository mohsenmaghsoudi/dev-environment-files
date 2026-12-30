-- nvim --clean -i NONE -n -l tests/db_profiles.lua
-- Only the installed Dadbod plugins are used. Clients and stores are fixtures.
local fn = vim.fn
local root = fn.tempname()
local lazy = fn.stdpath("data") .. "/lazy/"
vim.opt.rtp:prepend(lazy .. "vim-dadbod")
vim.opt.rtp:prepend(lazy .. "vim-dadbod-ui")
vim.opt.rtp:prepend(fn.getcwd())
vim.env.XDG_CONFIG_HOME = root .. "/config"
vim.env.XDG_DATA_HOME = root .. "/data"
vim.env.DBUI_URL, vim.env.DBUI_NAME = nil, nil
local data = fn.stdpath("data")
assert(vim.startswith(data, root) and vim.startswith(fn.stdpath("config"), root))
fn.mkdir(data, "p")
fn.mkdir(fn.stdpath("config") .. "/scripts", "p")
fn.writefile(fn.readfile("scripts/db_profile.py"), fn.stdpath("config") .. "/scripts/db_profile.py")
vim.cmd("runtime plugin/dadbod.vim")
vim.cmd("runtime plugin/db_ui.vim")

local function mock(program, body)
  local file = root .. "/" .. program
  fn.writefile(vim.split("#!/bin/sh\nset -eu\n" .. body, "\n"), file)
  assert(fn.setfperm(file, "rwx------") == 1)
end

vim.env.PATH = root .. ":" .. vim.env.PATH
vim.env.PROFILE_TEST_KEY = "ShellSecret"
mock(
  "secret-tool",
  [[
test "$*" = "lookup nvim-db old-shop"
test -z "$(cat)"
printf KeepSecret
]]
)
mock(
  "vault",
  [[
test "$*" = "kv get -mount=secret -field=password shop" || { echo SensitiveError >&2; exit 1; }
printf VaultSecret
]]
)
local client = [=[
case "$*" in *Secret*) exit 7 ;; esac
case "${0##*/}" in
  psql)
    test -z "${PGPASSWORD-}"
    test "$(stat -Lc %a "$PGPASSFILE")" = 600
    grep -Fxq 'localhost:5432:shop:app:ShellSecret' "$PGPASSFILE"
    case "$*" in *dtvm*) echo 'public|inventory|table|app'; exit ;; esac ;;
  mysql|mariadb)
    file=${1#--defaults-file=}
    test "$(stat -Lc %a "$file")" = 600
    grep -Fxq 'password="KeepSecret"' "$file"
    case "$*" in *'show tables'*) printf 'Tables\ninventory\n'; exit ;; esac ;;
  sqlcmd) test "$SQLCMDPASSWORD" = "VaultSecret" ;;
  redis-cli) test "$REDISCLI_AUTH" = 'FileSecret # $HOME' ;;
  clickhouse) test "$CLICKHOUSE_PASSWORD" = "ShellSecret" ;;
  snowsql) test "$SNOWSQL_PWD" = "VaultSecret" ;;
  presto) test "$CUSTOM_PASSWORD" = "ShellSecret" ;;
esac
cat
]=]
for _, program in ipairs({ "mysql", "mariadb", "sqlcmd", "psql", "redis-cli", "clickhouse", "snowsql", "presto" }) do
  mock(program, client)
end

local file = root .. "/my project.env"
fn.writefile({ "export PROFILE_TEST_KEY = 'FileSecret # $HOME'" }, file)
local pg = "postgresql://app@localhost:5432/shop"
fn.writefile(
  { vim.json.encode({
    old = { url = "mysql://app@localhost:3306/shop", keepass = "old-shop" },
  }) },
  data .. "/mysql-profiles.json"
)
local entries = {
  shop = { url = pg, env = "PROFILE_TEST_KEY" },
  maria = { url = "mariadb://app@localhost:3306/shop", keepass = "old-shop" },
  file = { url = "redis://localhost:6379/0", env = "PROFILE_TEST_KEY", file = file },
  tls = { url = "rediss://app@localhost:6379/0", env = "PROFILE_TEST_KEY", file = file },
  server = { url = "sqlserver://app@localhost:1433/shop", vault = "secret/shop" },
  snow = { url = "snowflake://app@account/shop", vault = "secret/shop" },
  ch = { url = "clickhouse://app@localhost:9000/shop", env = "PROFILE_TEST_KEY" },
  other = { url = "presto://app@localhost:8080/shop", env = "PROFILE_TEST_KEY", password_env = "CUSTOM_PASSWORD" },
  lite = { url = "sqlite://" .. root .. "/local.sqlite" },
  typo = { url = "postgre://app@localhost/shop" },
  unknown = { url = "unknown://app@localhost/shop", env = "PROFILE_TEST_KEY", password_env = "CUSTOM_PASSWORD" },
  missing = { url = pg, env = "PROFILE_TEST_MISSING", file = file },
  denied = { url = pg, vault = "secret/denied" },
  bad = { url = "mysql://app:Forbidden@localhost/shop", env = "PROFILE_TEST_KEY" },
  mixed = { url = pg, env = "PROFILE_TEST_KEY", vault = "secret/shop" },
  unsafe = { url = pg .. "?host=other", env = "PROFILE_TEST_KEY" },
  relative = { url = pg, file = ".env", env = "PROFILE_TEST_KEY" },
}
fn.writefile({ vim.json.encode(entries) }, data .. "/db-profiles.json")
local errors = {}
local notify = vim.notify
vim.notify = function(msg)
  table.insert(errors, msg)
end
require("mohsen.plugins.backend.database").init()
vim.notify = notify
assert(#errors == 6, vim.inspect(errors))
assert(not vim.inspect(errors):find("Forbidden"))
local urls = {}
for _, db in ipairs(vim.g.dbs) do
  urls[db.name] = db.url
end
assert(urls.lite == entries.lite.url and not urls.bad and not urls.mixed and not urls.relative and not urls.unsafe)
assert(not urls.typo and not urls.unknown)
assert(not vim.inspect(vim.g.mohsen_db_commands):find("Secret"))
local dispatch = fn["db#adapter#dispatch"]
for _, name in ipairs({ "shop", "maria", "old", "file", "tls", "server", "snow", "ch", "other" }) do
  local url = assert(urls[name], name)
  assert(fn["db#resolve"](url) == url)
  local cmd = dispatch(url, "interactive")
  assert(cmd[1] == "python3" and not vim.inspect(cmd):find("Secret"))
  local result = vim.system(cmd, { text = true, stdin = "SQL input" }):wait(5000)
  assert(result.code == 0 and result.stdout == "SQL input", name .. " " .. result.stderr)
  assert(fn["db#connect"](url) == url)
end
for _, name in ipairs({ "shop", "maria", "old" }) do
  assert(vim.deep_equal(dispatch(urls[name], "tables"), { "inventory" }))
end
for _, name in ipairs({ "missing", "denied" }) do
  local result = vim.system(dispatch(urls[name], "interactive"), { text = true }):wait(5000)
  assert(result.code ~= 0 and not result.stderr:find("SensitiveError") and not result.stderr:find("Secret"))
end
assert(dispatch(pg, "interactive")[1] == "psql")
assert(dispatch("mysql://localhost/shop", "interactive")[1] == "mysql")
assert(not pcall(dispatch, urls.shop:gsub("localhost", "other"), "interactive"))
local dbs = { Shop = pg }
require("mohsen.utils.db_profiles").add(dbs, "shop", "sqlite:///example", true)
assert(dbs["shop (.env)"] == "sqlite:///example")
fn.writefile({ "DBUI_NAME=SHOP", "DBUI_URL=" .. urls.lite }, root .. "/.env")
vim.cmd.edit(root .. "/main.txt")
local env = require("mohsen.utils.env")
env.toggle()
local names = {}
for _, db in ipairs(fn["db_ui#connections_list"]()) do
  names[db.name] = true
end
assert(names["SHOP (.env)"] and names.shop, vim.inspect(names))
env.toggle()
vim.cmd.DBProfiles()
assert(fn.expand("%:p") == data .. "/db-profiles.json")
vim.cmd("DBProfiles!")
assert(fn.expand("%:p") == data .. "/mysql-profiles.json")
print("Database profile checks passed")
