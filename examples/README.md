# Neovim inventory lab

Open ../docs/backend-lab-fa.html in a browser for the Persian walkthrough. Run these commands from this directory. The scripts expect Docker Compose v2, uv, Python 3, Go 1.24+, .NET SDK 10.0.4xx or newer 10.x, Neovim with this configuration and its language tools, curl and psql.

```sh
bash prepare.sh
bash keys.sh
python3 check.py
bash debug.sh
```

Preparation starts one local PostgreSQL 16 container, installs project dependencies, applies the Python and .NET baselines and runs three stock tests per app with coverage. The initialization SQL runs only on the first start with a new volume. Keep the sample credentials local. All four databases share a demonstration account. The separate database names prevent accidental row collisions. The account can access all four databases.

The mapping check loads a test file in each project, checks Normal-mode mappings and completion configuration, then runs Space Ta and verifies that Space tm moves the test file into its own tab while requests.http stays behind. The API check requires the four ports to be free. It checks the database name and an inherited SHOP_LABEL on each health endpoint, starts and stops its own servers, drives Kulala through Neovim, checks 16 responses per server and reads the rows back inside the container. It overwrites inventory ID 1 and removes ID 2. Use the supplied disposable databases only. The debugger check starts each application with the configured debugger, sends a Kulala PUT and checks the four expected stop lines and the final response. The HTML lists manual checks separately.

| Directory | Entry | Start in Neovim | Port | Database |
| --- | --- | --- | --- | --- |
| fastapi | app/main.py | Space PU then app.main:app | 8000 | shop_fastapi |
| flask | app.py | Space PF then app | 5000 | shop_flask |
| go | main.go | Space Gr | 8091 | shop_go |
| dotnet | Shop/Program.cs | Space Cp then Shop/Shop.csproj, Space Cr | 5180 | shop_dotnet |

Start Neovim in the selected directory. Open requests.http and press Space Ha. Run errors.http one request at a time with Space Hs. Stop the development server before starting the debugger. The stock rule maps 0 to empty, 1–4 to low, and 5 or more to ready. Negative input returns HTTP 422.

From this directory, run `docker compose stop postgres` to stop the server while retaining data. Run `docker compose up -d --wait postgres` to resume.

## Load a project .env

Choose one method. Both use the same launch keys in the table above.

**Project file** — From `examples/`, copy the local template once if needed and open the code normally.

```sh
cd fastapi
test -e .env || cp .env.example .env
nvim app/main.py
```

| Working directory | Template → local file | Open |
| --- | --- | --- |
| fastapi | `.env.example` → `.env` | `nvim app/main.py` |
| flask | `.env.example` → `.env` | `nvim app.py` |
| go | `.env.example` → `.env` | `nvim main.go` |
| dotnet | `Shop/.env.example` → `Shop/.env` | `nvim Shop/Program.cs` |

Press `Space oe` once in the code window. Check the **Enabled** path. Only enable trusted files. Keep private values out of the committed templates. If a file already exists, merge missing keys manually.

**Shell variables** — From `examples/`, run the following in a terminal. Skip `Space oe`. If these values are already exported, just open the file.

```sh
cd fastapi
export SHOP_LABEL=terminal
export DBUI_NAME=shop_fastapi
export DBUI_URL=postgresql://shop:shop_local@127.0.0.1:55432/shop_fastapi
nvim app/main.py
```

**Check the result** — Press `Space PU`, clear the prompt with `Ctrl+u`, enter `app.main:app` and press Enter. In the code window run `:e +2 requests.http` and press `Space Hs`. The label should be `workshop` with the template or `terminal` with the exports above. All four APIs return the database name and label. With neither source, the label defaults to `local`. If you already have a Go file from an older copy, add `SHOP_LABEL=workshop` to `go/.env` if missing.

- The toggle applies per project for this session. File values override matching exports for new launches. Other exports remain available. Stop the service with `Space ot` → Enter → Stop, then use its launch key again. This works for Go with the toggle on or off.
- `DBUI_NAME` and `DBUI_URL` configure Dadbod. The apps and migrations have their own connections. Reopen `Space Bb` from the source file after edits. Choose the entry ending in `(.env)` if both connections appear. Existing SQL buffers keep their original connection.
- `:echo $DBUI_NAME` only shows the inherited name. Changing exports requires reopening Neovim from that terminal. Use `unset SHOP_LABEL DBUI_NAME DBUI_URL` there to clear them.

## Switch between Go programs

From the examples directory, open this small command-line project. It needs no database.

```sh
cd go-multi
test -e .env || cp .env.example .env
nvim cmd/api/main.go
```

1. Press `Space oe` once. Press `Space Gp` and choose `./cmd/worker`.
2. Press `Space Gr`. Expect `worker workshop`. Return with `Ctrl+w w` and use `Space Gb` to build `bin/worker`. Return to the source file and use `Space ox` → `./bin/worker` to verify the compiled program prints `worker workshop`.
3. Return to the source file. Pick `./cmd/api` with `Space Gp` and run again. Expect `api workshop`. Build again with `Space Gb` from the source window to create `bin/api`. Both binaries can coexist. This also works for packages directly under `./api` and `./worker`. The selection lasts for this module and session. The inventory API in `go/` has only one main package, so it starts directly.

## Check .NET project selection

Open a C# file and run `:checkhealth vim.lsp` to confirm Roslyn is attached. It uses a dedicated `--stdio` process. Press `Space Cs` to restart the language server if needed.

1. From `examples/dotnet`, open `nvim Shop/Program.cs`. Select `Shop/Shop.csproj` with `Space Cp` and enable `Shop/.env` with `Space oe` if needed.
2. Run `:e Shop.Tests/InventoryTests.cs`, press `Space Cn` and check for `Shop.Tests.csproj` before choosing **list**. Return to the code window. `Space Cr` still launches Shop.
3. Press `Space CM`. For **EF Core target project**, choose `Shop/Shop.csproj`. For **EF Core startup project**, choose `Shop/Shop.csproj` again. Select **migrations list**. Expect `InventoryBaseline` after setup. This leaves the `Space Cp` choice intact.
4. In a split solution, choose the project containing migrations (for example `Shop.Infrastructure`) first and the application (for example `Shop.Api`) second. EF runs from the application directory, using its enabled environment. Check both names before applying any database update.

## Test and debug

In any API project, enable the file in the source window, open a test and press `Space Tt` or `Space Ta`. For .NET use the startup selection above. An enabled test project file takes priority. VSTest uses Python 3 to prepare a private temporary settings file. It is cleaned up on completion, failure or cancellation, with a fallback on normal exit. Microsoft.Testing.Platform has independent settings.

Stop the server before debugging. Press F5 in the application source, select the API profile, then send the first request in `requests.http` with `Space Hs`. Expect `workshop` with the template. Press `Space dq` to stop the session. In the source window, turn off `Space oe` and press F5 for a fresh launch to see the inherited label or `local`. Use the same profile. An in-place restart may retain the prior environment. If you only edited the file, leave it enabled. The debugger resolves relative paths against the configured `cwd` or the directory shown by `:pwd` before reading the enabled file. Explicit profile variables win. Text such as `${workspaceFolder}` inside the project file stays literal. For Go, use `Space Tt` to check pass or fail after debugging a test. The adapter can display a debug run as skipped.

## Verify the debugger environment

Use the disposable databases after `bash prepare.sh`. Stop all four apps, leave PostgreSQL running and start in `examples/`. Run the first command with shell variables. Review the four local files before opting into file mode. The loop preserves existing files.

```sh
SHOP_LABEL=terminal LAB_DEBUG_ENV=0 bash debug.sh
for folder in fastapi flask go dotnet/Shop; do
  test -e "$folder/.env" || cp "$folder/.env.example" "$folder/.env"
done
SHOP_LABEL=terminal LAB_DEBUG_ENV=1 bash debug.sh
```

Each run starts four fresh debugger sessions and checks `GET /health` before testing breakpoints. Look for `debugger environment verified` for each app. The first run expects `terminal`. The second uses `Space oe` and expects the label from each file (`workshop` with the templates). The check never prints the file contents. For VSTest, a timeout also removes temporary settings without interrupting a long test.

## Try another language

Use `Space ox` to run a command with the same project environment. This optional Node.js example needs only Node.js and the Neovim configuration. Run these commands from `examples/`.

```sh
cd javascript
test -e .env || cp .env.example .env
SHOP_LABEL=terminal nvim main.js
```

1. In Normal mode press `Space ox`, type `node main.js` and press Enter. Expect `terminal`.
2. Return to the code window with `Ctrl+w w`. Press `Space oe` once. Run `Space ox` → `node main.js` again. The prompt shows `[.env]` and the output should be `workshop`.
3. Return to the source file, press `Space oe` again and rerun. Expect `terminal`. The program reads `process.env.SHOP_LABEL` and defaults to `local`.
4. In any other project, put a trusted `.env` at the project root and substitute the command you normally use, such as `cargo run` or `php index.php`. Check the directory in the prompt. Only run trusted commands.

Each API demonstrates the same setting. See `fastapi/app/main.py:22`, `flask/app.py:14`, `go/main.go:54` and `dotnet/Shop/Program.cs:14`. Use `Space ox` → `printenv SHOP_LABEL` to check this non-secret variable before starting a server. `Space os`, regular terminals and Kulala have separate environment handling. Kulala reads the response from the running app.

## Query PostgreSQL in Dadbod

1. Start the database container. The API can be stopped. If the panel says **No connections**, check the exports or the path in the **Enabled** message and the `DBUI_URL` entry in that file.
2. Press `Space Bb`, highlight the connection with `j` or `k` and press Enter. Choose **New query**. To browse rows instead, expand **Schemas → public → inventory → List**, then press `Space S` in the SQL buffer.
3. Press `i`, paste the following SQL, then press Esc.

```sql
SELECT current_database();
SELECT id, name, quantity FROM inventory ORDER BY id;
SELECT COUNT(*) AS total FROM inventory;
```

4. Press `Space S` for all statements. Return to the SQL window with `Ctrl+w w` if needed. Move to line 3 with `3G`, press `V` and then `Space S` for the count alone. After the sample requests on a fresh database, expect one row with ID 1, Pen and quantity 3. An empty table is valid before the first PUT.
5. **Saving can execute the whole SQL buffer.** Review every statement before using `:w` or `Space W`. For this read-only exercise, press `Space W`, enter `inventory_report.sql` and reopen it under **Saved queries**. Use `Space Bf` in the query window to find it in the tree.
