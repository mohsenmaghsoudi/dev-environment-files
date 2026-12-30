-- Check the installed mappings, run the directory suite and move a split into a tab.
local ft = vim.bo.filetype
local server = ({ python = "pyright", go = "gopls", cs = "roslyn" })[ft]
local languages = {
  python = "Pe Pv Pr Pi PF PU Po Pf Pt Pa Pn PC PM Pm Pc",
  go = "Gp Gr Gb Gv Gg Gt GT Gc GC Ga Gf Ge GI Gi Gm GM Gw Gax Gaj Gad Grt Gl Gd Gh GR Go GL",
  cs = "Cp Cr Cw CB Cn CM Ch CL Cf Ci Cs Cl Co Cb",
}
local leader = [[
Hs Ha Hr Hq Hb Bb Bp Ba Bf oe ox ot or os ld
Tt TT Ta Tl Td TS Ts To TO Tw Tc TC Tv
dd dn di do dC db dB dr dR dq dc du de
mp ll D rn ca rs ff fs ft fc fo fr ee ef ec er sv sh se sx sm to tx tn tp tf tm
nh + - r rr R xw xd xl xq xt lg gd gh gq wr ws
]]
local normal = "gd gD gR gt gi K gl [d ]d [T ]T [t ]t gcc gbc <F5> <F9> <F10> <F11> <S-F11>"
local function verify()
  assert(
    vim.wait(20000, function()
      return #vim.lsp.get_clients({ bufnr = 0, name = server }) > 0 and vim.fn.maparg(" rn", "n") ~= ""
    end),
    server .. " not attached"
  )
  local count = 0
  local function check(keys, prefix)
    for k in keys:gmatch("%S+") do
      local map = vim.fn.maparg(prefix .. k, "n", false, true)
      assert(map.lhs, "Missing " .. prefix .. k)
      local cmd = (map.rhs or ""):match("<[cC]md>(Go%a+)")
      if cmd then
        assert(vim.fn.exists(":" .. cmd) == 2, "Missing " .. cmd)
      end
      count = count + 1
    end
  end
  check(leader .. languages[ft], " ")
  check(normal, "")
  assert(vim.fn.exists(":DBProfiles") == 2, "Space Bp needs :DBProfiles")
  require("lazy").load({ plugins = { "nvim-cmp" } })
  local cmp = require("cmp").get_config().mapping
  for _, k in ipairs({ "<C-J>", "<C-K>", "<C-Space>", "<C-B>", "<C-F>", "<C-E>", "<CR>" }) do
    assert(cmp[k], "Missing completion mapping " .. k)
  end
  print(ft .. " checked " .. count .. " normal mappings and 7 completion bindings")
  local neo = require("neotest")
  vim.api.nvim_feedkeys(" Ta", "mx", false)
  assert(
    vim.wait(60000, function()
      for _, id in pairs(neo.state.adapter_ids()) do
        local c = neo.state.status_counts(id)
        if c and c.passed == 3 and c.failed == 0 then
          return true
        end
      end
    end, 150),
    "Space Ta did not pass all three tests"
  )
  vim.wait(650) -- Allow Neotest to finish streaming output before exiting.
  print("Space Ta passed for " .. vim.fn.getcwd())

  local original = vim.api.nvim_get_current_tabpage()
  local buf = vim.api.nvim_get_current_buf()
  vim.cmd("vsplit requests.http")
  local http = vim.api.nvim_get_current_buf()
  vim.cmd("wincmd p")
  vim.api.nvim_feedkeys(" tm", "mx", false)
  assert(vim.api.nvim_get_current_tabpage() ~= original and vim.api.nvim_get_current_buf() == buf)
  local remaining = vim.api.nvim_tabpage_list_wins(original)
  assert(#remaining == 1 and vim.api.nvim_win_get_buf(remaining[1]) == http, "Original split layout is wrong")
  print("Space tm moved the test file and left requests.http in the original tab")
end
local ok, err = pcall(verify)
if not ok then
  print(err)
  vim.cmd("cquit 1")
end
vim.g.lab_passed = true
