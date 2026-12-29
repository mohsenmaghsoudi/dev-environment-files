-- Invoked by check.py with the user's Neovim config in a fresh process.
local project = vim.fn.fnamemodify(vim.fn.getcwd(), ":t")
local responses = {}
local function press(keys)
  assert(vim.fn.maparg(" " .. keys, "n") ~= "", "Missing mapping " .. keys)
  vim.api.nvim_feedkeys(" " .. keys, "mx", false)
end

local function check()
  local win = vim.api.nvim_get_current_win()
  require("kulala.api").on("after_request", function(event)
    table.insert(responses, { code = event.response.response_code, body = event.body })
  end)
  local function send(keys, expected)
    local offset = #responses
    press(keys)
    assert(
      vim.wait(15000, function()
        return #responses >= offset + #expected
      end),
      "Timeout " .. keys
    )
    vim.wait(150)
    assert(#responses == offset + #expected, "Extra response")
    for i, want in ipairs(expected) do
      local got = responses[offset + i]
      assert(got.code == want[1], vim.inspect({ want = want, got = got }))
      if want[2] == "health" then
        assert(vim.json.decode(got.body).database == "shop_" .. project)
      elseif want[2] then
        local item = vim.json.decode(got.body)
        assert(
          item.stock == want[2] and item.quantity == want[3] and item.id == want[4] and item.name == "Pen",
          got.body
        )
      end
    end
    vim.api.nvim_set_current_win(win)
  end
  local low = { 200, "low", 3, 1 }
  local ready = { 200, "ready", 5, 2 }
  local health = { 200, "health" }
  vim.api.nvim_win_set_cursor(win, { 2, 0 })
  send("Ha", { health, low, low, { 204 }, { 201, "empty", 0, 2 }, ready, ready, { 204 } })
  send("Hs", { health })
  send("Hr", { health })
  vim.cmd.edit("errors.http")
  local expected = { low, { 409 }, { 422 }, low, { 204 }, { 404 } }
  local i = 0
  for line, text in ipairs(vim.api.nvim_buf_get_lines(0, 0, -1, false)) do
    if text:match("^%u+ http") then
      i = i + 1
      vim.api.nvim_win_set_cursor(win, { line, 0 })
      send("Hs", { expected[i] })
    end
  end
  assert(i == #expected)
  press("Hq")
  vim.wait(100)
  assert(vim.fn.expand("%:t") ~= "errors.http", "HTTP buffer still open")
  press("Hb")
  vim.wait(250)
  assert(vim.api.nvim_buf_get_name(0):lower():find("scratch"), "No scratchpad")
  print("Kulala passed " .. #responses .. " responses for " .. project)
end
local ok, err = pcall(check)
if not ok then
  print(vim.inspect(responses), err)
  vim.cmd("cquit 1")
end
vim.g.lab_passed = true
