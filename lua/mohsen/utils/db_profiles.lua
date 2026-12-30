-- Bind each secret to a destination in the user's data directory. A project
-- can supply a DBUI_URL, but cannot select a password provider or its target.
local M = {}
local data = vim.fn.stdpath("data")
local path = data .. "/db-profiles.json"
local legacy = data .. "/mysql-profiles.json"
local script = vim.fn.stdpath("config") .. "/scripts/db_profile.py"
local template = [[{
  "shop-shell": {
    "url": "postgresql://shop@127.0.0.1:55432/shop_fastapi",
    "env": "SHOP_DB_PASSWORD"
  },
  "shop-file": {
    "url": "postgresql://shop@127.0.0.1:55432/shop_fastapi",
    "env": "SHOP_DB_PASSWORD",
    "file": "~/Projects/shop/.env"
  },
  "shop-keepass": {
    "url": "mysql://shop@127.0.0.1:3306/shop",
    "keepass": "shop"
  },
  "shop-vault": {
    "url": "sqlserver://shop@127.0.0.1:1433/shop",
    "vault": "secret/shop"
  },
  "local": { "url": "sqlite:///tmp/shop.sqlite" }
}]]

local delivery = {
  postgresql = "pgpass",
  mysql = "defaults",
  mariadb = "defaults",
  redis = "REDISCLI_AUTH",
  rediss = "REDISCLI_AUTH",
  sqlserver = "SQLCMDPASSWORD",
  clickhouse = "CLICKHOUSE_PASSWORD",
  snowflake = "SNOWSQL_PWD",
}

-- DBUI asks every adapter for its file type when opening the drawer. Reject
-- unknown schemes individually, even in Lazy's init phase before Dadbod loads.
local aliases = { sqlite3 = "sqlite", rediss = "redis", ["mongodb+srv"] = "mongodb" }
local function known_adapter(scheme)
  local name = (vim.g.db_adapters or {})[scheme] or aliases[scheme] or scheme
  local adapter = name:gsub("-", "_"):gsub("[+.]", "#")
  if vim.g["db_adapter_" .. adapter] then
    return true
  end
  local file = "autoload/db/adapter/" .. adapter:gsub("#", "/") .. ".vim"
  if #vim.api.nvim_get_runtime_file(file, false) > 0 then
    return true
  end
  local lazy = package.loaded["lazy.core.config"]
  local plugin = lazy and lazy.plugins["vim-dadbod"]
  return plugin and vim.fn.filereadable(plugin.dir .. "/" .. file) == 1
end

local function destination(scheme, url)
  -- A deliberately limited URL grammar prevents credentials, extra client
  -- flags or a second destination from being supplied through URL parameters.
  local address, query = url:match("^[a-z0-9_]+://([^?]+)(.*)$")
  assert(address)
  local user, target = address:match("^([%w_][%w_.-]*)@(.+)$")
  if not user and (scheme == "redis" or scheme == "rediss") then
    target = address
  end
  assert(target)
  local host, port, db = target:match("^([%w_][%w_.-]*)(:?%d*)/(.*)$")
  assert(host)
  if port ~= "" then
    local number = tonumber(port:sub(2))
    assert(number and number >= 1 and number <= 65535)
  end
  if scheme == "redis" or scheme == "rediss" then
    assert(db:match("^%d*$"))
  else
    assert(db:match("^[%w_][%w_.-]*$"))
  end
  assert(
    query == ""
      or (scheme == "postgresql" and vim.tbl_contains({
        "?sslmode=require",
        "?sslmode=verify-ca",
        "?sslmode=verify-full",
      }, query))
      or (scheme == "clickhouse" and query == "?secure=1")
      or (scheme == "sqlserver" and query == "?encrypt=1")
  )
  return target
end

local function password_mode(scheme, profile)
  local mode = delivery[scheme]
  if profile.password_env then
    assert(not mode and profile.password_env:match("^[A-Z][A-Z0-9_]*$"))
    assert(
      profile.password_env:match("PASSWORD$")
        or profile.password_env:match("_PWD$")
        or profile.password_env:match("_TOKEN$")
    )
    mode = profile.password_env
  end
  return assert(mode)
end

local function credentials(profile)
  local provider, key
  for _, source in ipairs({ "env", "keepass", "vault" }) do
    if profile[source] ~= nil then
      assert(not provider)
      provider, key = source, profile[source]
    end
  end
  assert(type(key) == "string" and key:match("^[%w_][%w_./-]*$"))
  if provider == "vault" then
    assert(key:match("^[%w_.-]+/[%w_]"))
  elseif provider == "env" then
    assert(key:match("^[%a_][%w_]*$"))
  end
  if profile.file then
    assert(provider == "env" and (profile.file:match("^/") or profile.file:match("^~/")))
    provider = "file"
  end
  return provider, key
end

local function parse(profile, name)
  assert(type(profile) == "table" and name:match("^[%w_][%w_.-]*$"))
  for field, value in pairs(profile) do
    assert(vim.tbl_contains({ "url", "env", "file", "vault", "keepass", "password_env" }, field))
    assert(type(value) == "string" and value ~= "" and not value:find("[%z\r\n]"))
  end
  local url = profile.url:gsub("^postgres:", "postgresql:"):gsub("^trino:", "presto:")
  local scheme = assert(url:match("^([a-z][a-z0-9_+.-]*):"))
  assert(known_adapter(scheme) and not url:find("#nvim-", 1, true))
  assert(not url:match("://[^/]*:[^/]*@") and not url:lower():find("[?&;]password="))
  if not profile.env and not profile.vault and not profile.keepass then
    assert(not profile.file and not profile.password_env)
    return url -- Use the native adapter, e.g. SQLite or OS authentication.
  end

  local target = destination(scheme, url)
  local mode = password_mode(scheme, profile)
  local provider, key = credentials(profile)
  -- Omit the user so that Dadbod never retries a failed lookup by prompting
  -- for a password and inserting it into a URL. Keep the native schema name.
  local id = scheme .. "://" .. target .. "#nvim-" .. name
  return id,
    {
      url = url,
      prefix = { "python3", "-I", script, provider, key, profile.file or "", mode },
    },
    scheme
end

function M.add(dbs, name, url, project)
  local taken = {}
  for k, item in pairs(dbs) do
    taken[vim.fn.tolower(type(k) == "number" and item.name or k)] = true
  end
  local base = name
  local i = 1
  while taken[vim.fn.tolower(name)] do
    assert(project, "duplicate database name")
    i = i + 1
    name = base .. (i == 2 and not vim.endswith(base, " (.env)") and " (.env)" or " " .. i)
  end
  if vim.islist(dbs) then
    table.insert(dbs, { name = name, url = url })
  else
    dbs[name] = url
  end
  return name
end

function M.setup()
  vim.api.nvim_create_user_command("DBProfiles", function(opts)
    local file = opts.bang and legacy or path
    vim.cmd.edit(vim.fn.fnameescape(file))
    if
      not opts.bang
      and vim.fn.filereadable(file) == 0
      and vim.fn.getline(1) == ""
      and vim.api.nvim_buf_line_count(0) == 1
    then
      vim.api.nvim_buf_set_lines(0, 0, -1, false, vim.split(template, "\n"))
    end
    vim.notify("Use password-free URLs. Save and restart Neovim to apply database profiles.")
  end, { bang = true, desc = "Edit database profiles (! for legacy MySQL)" })

  local dbs = vim.g.dbs or {}
  local commands, schemes = {}, {}
  for _, file in ipairs({ legacy, path }) do
    if vim.fn.filereadable(file) == 1 then
      local ok, profiles = pcall(function()
        return vim.json.decode(table.concat(vim.fn.readfile(file), "\n"))
      end)
      if not ok or type(profiles) ~= "table" or vim.islist(profiles) then
        vim.notify("Expected a JSON object in " .. file, vim.log.levels.ERROR)
      else
        for name, profile in pairs(profiles) do
          local valid = pcall(function()
            local id, command, scheme = parse(profile, name)
            M.add(dbs, name, id)
            if command then
              commands[id] = command
              schemes[scheme] = scheme == "rediss" and "redis" or scheme
            end
          end)
          if not valid then
            vim.notify("Invalid or duplicate database profile " .. name .. " in " .. file, vim.log.levels.ERROR)
          end
        end
      end
    end
  end
  if next(dbs) then
    vim.g.dbs = dbs
  end
  if next(commands) then
    vim.g.mohsen_db_commands = commands
    vim.g.mohsen_db_schemes = schemes
    for scheme in pairs(schemes) do
      vim.g["db_adapter_" .. scheme] = "mohsen#db#" .. scheme .. "_"
    end
  end
end

return M
