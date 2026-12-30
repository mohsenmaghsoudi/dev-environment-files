-- Only for disposable headless sessions launched by debug.sh.
assert(#vim.api.nvim_list_uis() == 0)
local projects = {
  fastapi = { port = 8000, profile = "FastAPI (Uvicorn)", target = "app.main:app", inside = 12 },
  flask = { port = 5000, profile = "Flask", target = "app", inside = 12 },
  go = { port = 8091, profile = "Debug", inside = 28 },
  dotnet = { port = 5180, profile = "Inventory", inside = 79 },
}
local name = vim.fn.fnamemodify(vim.fn.getcwd(), ":t")
local project = assert(projects[name])
local dap = require("dap")
local stops = 0
local function press(key)
  vim.api.nvim_feedkeys(vim.keycode(key), "mx", false)
end

-- Answer just the two prompts used by these launchers.
vim.fn.input = function(prompt, default)
  if prompt:find(" app: ", 1, true) then
    return project.target
  end
  return default or ""
end
vim.ui.select = function(items, _, callback)
  for i, item in ipairs(items) do
    local label = type(item) == "table" and item.name or item
    if label == project.profile or (name == "dotnet" and tostring(label):match("/Shop%.dll$")) then
      return callback(item, i)
    end
  end
  callback(nil)
end
dap.listeners.after.event_stopped.lab = function()
  stops = stops + 1
end

local function check()
  local socket = assert(vim.uv.new_tcp())
  local available = socket:bind("127.0.0.1", project.port) and socket:listen(1, function() end)
  socket:close()
  assert(available, "Stop the server on port " .. project.port .. " first")
  local expected_label = vim.env.SHOP_LABEL
  if vim.env.LAB_DEBUG_ENV == "1" then
    local env = require("mohsen.utils.env")
    press(" oe")
    local values = env.values(env.root())
    assert(values and values.SHOP_LABEL, "Copy the trusted .env.example to .env in " .. env.root())
    expected_label = values.SHOP_LABEL
  end
  local line = vim.fn.search("label .*tock(quantity)")
  assert(line > 0, "Stock call not found")
  press("<F9>")
  vim.wait(200)
  press(name == "dotnet" and " Cl" or "<F5>")
  local url = "http://127.0.0.1:" .. project.port .. "/health"
  local health
  assert(
    vim.wait(45000, function()
      local res = vim.system({ "curl", "--noproxy", "*", "--max-time", "1", "-sf", url }):wait()
      if res.code == 0 then
        health = vim.json.decode(res.stdout)
        return health.database == "shop_" .. name
      end
    end, 300),
    "Debug server did not start"
  )
  if expected_label then
    assert(health.label == expected_label, name .. " debugger used the wrong SHOP_LABEL")
    print(name .. " debugger environment verified")
  end

  local response
  vim.cmd("split +5 requests.http")
  require("kulala.api").on("after_next_request", function(event)
    response = event
  end)
  local expected = { line, project.inside, line, line + 1 }
  for i, key in ipairs({ " Hs", "<F11>", "<S-F11>", "<F10>" }) do
    press(key)
    assert(
      vim.wait(7000, function()
        return stops >= i and dap.session() and dap.session().current_frame
      end),
      "No stop after " .. key
    )
    vim.wait(250)
    local frame = dap.session().current_frame
    print(name, key, frame.name, frame.line)
    assert(frame.line == expected[i], "Expected line " .. expected[i])
  end
  press("<F5>")
  assert(
    vim.wait(5000, function()
      return response ~= nil
    end),
    "No HTTP response"
  )
  assert(response.response.response_code == 200 and vim.json.decode(response.body).stock == "low")
  press(" dc")
  -- Let the UI finish queued stack requests before disconnecting debugpy.
  if project.target then
    vim.wait(500)
  end
end
local ok, err = pcall(check)
if dap.session() then
  press(" dq")
end
vim.wait(1100)
if not ok or dap.session() then
  print(err or "Debug session still active")
  vim.cmd("cquit 1")
end
print(name .. " debugger and Kulala passed")
vim.g.lab_passed = true
