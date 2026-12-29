#!/usr/bin/env bash
# Use a fresh editor per server. Never run debug.lua inside an interactive session.
set -euo pipefail
cd "$(dirname "$0")"
args=(--headless -i NONE -n)
if [[ -n ${LAB_NVIM_INIT:-} ]]; then args+=(-u "$LAB_NVIM_INIT"); fi
debug_project() {
  (cd "$1" && nvim "${args[@]}" "$2" '+luafile ../debug.lua' '+lua if not vim.g.lab_passed then vim.cmd("cquit 1") end' '+qa!')
  echo
}
debug_project fastapi app/main.py
debug_project flask app.py
debug_project go main.go
debug_project dotnet Shop/Program.cs
