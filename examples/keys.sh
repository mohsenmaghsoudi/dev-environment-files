#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
args=(--headless -i NONE -n)
if [[ -n ${LAB_NVIM_INIT:-} ]]; then args+=(-u "$LAB_NVIM_INIT"); fi
test_project() {
  (cd "$1" && nvim "${args[@]}" "$2" '+luafile ../keys.lua' '+lua if not vim.g.lab_passed then vim.cmd("cquit 1") end' '+qa!')
  echo
}
nvim "${args[@]}" "+luafile isolation.lua"
echo
test_project fastapi tests/test_stock.py
test_project flask tests/test_stock.py
test_project go main_test.go
test_project dotnet Shop.Tests/InventoryTests.cs
