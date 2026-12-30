-- From the config root: nvim --headless -i NONE -n "+luafile tests/project_env.lua"
assert(#vim.api.nvim_list_uis() == 0, "Run this test in a separate headless Neovim process")
local function verify()
  local root = vim.fn.tempname()
  vim.fn.mkdir(root, "p")
  vim.api.nvim_set_current_dir(root)
  vim.g.db_ui_save_location = root .. "/dbui"
  vim.env.DBUI_NAME = "shell"
  vim.env.DBUI_URL = "sqlite://" .. root .. "/shell.sqlite"
  vim.env.SHOP_LABEL = "terminal"
  vim.env.KEEP_ME = "inherited"
  local env = require("mohsen.utils.env")
  local win = vim.api.nvim_get_current_win()

  local function press(keys)
    vim.api.nvim_feedkeys(" " .. keys, "mx", false)
  end

  local function launch(expected)
    local cmd = { "sh", "-c", [[test "$SHOP_LABEL" = "$1" && test "$KEEP_ME" = inherited]], "test", expected }
    local task = require("mohsen.utils.tasks").start(cmd, root)
    assert(vim.wait(5000, function()
      return task:is_complete()
    end))
    assert(task.exit_code == 0, "Incorrect environment for " .. expected)
    assert(vim.env.SHOP_LABEL == "terminal" and vim.env.DBUI_NAME == "shell")
    vim.api.nvim_set_current_win(win)
  end

  local function check_panel(expected)
    local names = {}
    for _, db in ipairs(vim.fn["db_ui#connections_list"]()) do
      names[db.name] = true
    end
    assert(names.shell and (names["project (.env)"] == true) == expected)
  end

  press("oe")
  assert(not env.values(root))
  press("Bb")
  check_panel(false)
  vim.api.nvim_set_current_win(win)
  vim.fn.writefile({
    'SHOP_LABEL="workshop"',
    "DBUI_NAME=project",
    "DBUI_URL=sqlite://" .. root .. "/project.sqlite",
    "LITERAL=$(echo ignored)",
  }, root .. "/.env")
  launch("terminal")
  press("oe")
  assert(env.values(root).LITERAL == "$(echo ignored)")
  assert(not env.values(root .. "/other"))
  check_panel(true)
  press("Bb")
  -- The drawer caches the connection separately from connections_list().
  -- Inspect it without asking a database client to connect.
  for _, name in ipairs({ "Project", "project" }) do
    local url = "sqlite://" .. root .. "/" .. name .. ".sqlite"
    vim.fn.writefile({ "SHOP_LABEL=workshop", "DBUI_NAME=project", "DBUI_URL=" .. url }, root .. "/.env")
    press("Bb")
    check_panel(true)
    local target = vim.fn.eval([[db_ui#drawer#get().dbui.dbs['project (.env)_g:dbs'].url]])
    assert(target == vim.fn["db_ui#resolve"](url), "Drawer kept the previous target after a case-only change")
    press("Bb")
  end
  launch("workshop")
  vim.fn.writefile({ "SHOP_LABEL=edited" }, root .. "/.env")
  launch("edited")
  press("Bb")
  check_panel(false)
  press("Bb")
  press("oe")
  launch("terminal")

  -- Exercise the command prompt in a nested file outside Neovim's cwd.
  local other = vim.fn.tempname()
  vim.fn.mkdir(other .. "/src", "p")
  vim.fn.writefile({ "SHOP_LABEL=second" }, other .. "/.env")
  vim.cmd.edit(vim.fn.fnameescape(other .. "/src/example.txt"))
  assert(env.root() == other)
  for i, expected in ipairs({ "terminal", "second", "terminal" }) do
    if i > 1 then
      press("oe")
    end
    press(vim.keycode("oxprintenv SHOP_LABEL > result.txt<CR>"))
    assert(
      vim.wait(5000, function()
        local output = other .. "/result.txt"
        return vim.fn.filereadable(output) == 1 and vim.fn.readfile(output)[1] == expected
      end),
      "Space ox did not use " .. expected
    )
    vim.api.nvim_set_current_win(win)
  end
end

local ok, err = xpcall(verify, debug.traceback)
if not ok then
  print(err)
  vim.cmd("cquit 1")
end
print("Project environment checks passed")
vim.cmd("qa!")
