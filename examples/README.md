# Neovim inventory lab

Run the commands below from `examples/`. If you downloaded the workshop ZIP, use the extracted `examples/` directory. The Persian walkthrough is in `docs/backend-lab-fa.html` in the Neovim configuration.

## First run

Start Docker. The shared setup prepares all four apps, even if you only plan to open one. It uses Docker Compose v2, uv with Python 3.13, Go 1.24+ and the .NET 10 SDK (10.0.4xx or a later 10.0 feature band). Allow uv to install Python 3.13 if needed. PostgreSQL uses `127.0.0.1:55432`.

```sh
bash prepare.sh
```

Expect three passing tests per app and coverage reports. The script starts PostgreSQL 16, installs dependencies and applies the Alembic and EF Core migrations. To avoid the Linux first-build error `MSB3552`, it builds `Shop.slnx` before running `dotnet ef database update --project Shop --no-build`. If an older copy failed here, run the updated script from this directory. EF skips migrations it has already applied.

The initialization SQL runs only on the first start with a new volume. Keep the sample credentials local. All four databases share a demonstration account that can access all four databases.

## Verify the configuration

After preparation succeeds, use Neovim with this configuration, its language tools and the locked plugins. The checks use Python 3 and curl. For manual PostgreSQL queries in Dadbod, install `psql` locally.

```sh
bash keys.sh
```

This checks the plugin commits and project isolation, waits for Pyright, gopls or Roslyn, verifies mappings including `Space Bp`, the `:DBProfiles` command and completion bindings, runs each suite with `Space Ta` and moves the test split into a tab with `Space tm`.

**For the full API and debugger checks**, leave PostgreSQL running and stop any apps on ports 8000, 5000, 8091 and 5180. Use only the disposable demo databases. These checks overwrite inventory ID 1 and remove ID 2.

```sh
python3 check.py
bash debug.sh
```

- `check.py` starts each server, checks the database name and inherited `SHOP_LABEL`, verifies 16 Kulala responses per app and reads back the rows with `psql` inside the container.
- `debug.sh` starts each debugger, sends a Kulala PUT and checks four breakpoint and stepping locations plus the final response. To check both variable sources, follow [Verify the debugger environment](#verify-the-debugger-environment).

## Daily use

Once setup has succeeded, start PostgreSQL and open one project. You can skip the verification scripts during normal development.

```sh
docker compose up -d --wait postgres
```

| Directory | Entry | Start in Neovim | Port | Database |
| --- | --- | --- | --- | --- |
| fastapi | app/main.py | Space PU then app.main:app | 8000 | shop_fastapi |
| flask | app.py | Space PF then app | 5000 | shop_flask |
| go | main.go | Space Gr | 8091 | shop_go |
| dotnet | Shop/Program.cs | Space Cp then Shop/Shop.csproj, Space Cr | 5180 | shop_dotnet |

Open the entry file from its project directory, for example `cd fastapi` then `nvim app/main.py`. Use the launch shortcut in the table. Once the server is ready, open `requests.http` and press `Space Ha`. Run `errors.http` one request at a time with `Space Hs`. Stop the development server before starting the debugger. The stock rule maps 0 to empty, 1–4 to low, and 5 or more to ready. Negative input returns HTTP 422.

To stop PostgreSQL and keep the data, return to `examples/` and run `docker compose stop postgres`.

## Check two projects in one session

From `examples/`, run this check with the configured Neovim and Python 3. It needs no database, app dependencies or personal environment files.

```sh
nvim --headless -i NONE -n "+luafile isolation.lua"
```

Expect a plugin count and `Project isolation checks passed`. Each scenario creates fresh temporary projects. The check inspects debugger requests without starting a server, tests empty overrides and interpreter selection, and verifies that a nested package ignores its parent's enabled file. It also checks a Python test in project B with only a Git marker while project A has a local `.venv`. Both a normal test and a debug launch must use B's interpreter selection and environment.

The check compares installed commits with `lazy-lock.json` and reports unused directories. Inspect them in `:Lazy`. Startup installation uses a temporary copy of the lockfile. If a pull changed the configuration, restart first. Review local plugin edits, run `:Lazy restore` to read the current pins from disk, restart and confirm with `:PluginCheck`. Keep the tested lockfile in Git.

For a manual check, run the following from `examples/`. Review the local FastAPI file before enabling it.

```sh
test -e fastapi/.env || cp fastapi/.env.example fastapi/.env
SHOP_LABEL=terminal nvim fastapi/app/main.py flask/app.py
```

1. In FastAPI press `Space oe`, then `Space ox` and enter `printenv SHOP_LABEL`. Expect `workshop` with the supplied template.
2. Return to the source window, run `:next` and repeat the command in Flask without enabling its file. Expect `terminal`. Check `Space Pe` in each project after preparation. Selecting with `Space Pv` leaves the terminal environment alone. Explicit deactivation can clear inherited virtual environment markers.
3. Return to the source window and run `:previous`. FastAPI still prints `workshop`. Start Neovim from a shell without project secrets when working across projects. Exported variables remain shared.

After preparing the examples, open `:edit flask/tests/test_stock.py` from that session. Press `Space Pe` to check the Flask interpreter, then `Space TT` to run the open file. `Space Ta` runs the working directory. For an external environment outside the working directory, select it with `Space Pv`.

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
- `DBUI_NAME` and `DBUI_URL` configure Dadbod. The apps and migrations have their own connections. Reopen `Space Bb` from the source file after edits. Choose the entry ending in `(.env)` if both connections appear. The drawer refreshes even if only the case of the database name changes under the same label. Choose **New query** and run `SELECT current_database();` on PostgreSQL to confirm the target. Existing SQL buffers keep their original connection.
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

In any API project, enable the file in the source window, open a test and press `Space Tt` or `Space Ta`. For .NET use the startup selection above. An enabled test project file takes priority. VSTest uses Python 3 to prepare a private temporary settings file after the build at test dispatch. The timeout removes it even when the runner stalls during startup. It is cleaned up on completion, failure or cancellation, with a fallback on normal exit. Microsoft.Testing.Platform has independent settings.

Stop the server before debugging. Press F5 in the application source, select the API profile, then send the first request in `requests.http` with `Space Hs`. Expect `workshop` with the template. Press `Space dq` to stop the session. In the source window, turn off `Space oe` and press F5 for a fresh launch to see the inherited label or `local`. Use the same profile. An in-place restart may retain the prior environment. If you only edited the file, leave it enabled. The debugger resolves relative paths against the configured `cwd` or the directory shown by `:pwd` before reading the enabled file. Python method, class and doctest launches follow the test file. Inline Python `env` wins over an explicit `envFile`, then the enabled project file, then shell values. In an explicit file, `NAME=` clears an existing value. With `:pwd` set to A and an absolute program in B, `envFile = "debug.env"` reads A/debug.env whether `cwd` is omitted or explicitly A. Neovim passes A to debugpy in both cases. The enabled project file still comes from B. A module launched with an assigned project directory resolves the relative file there. The toggle controls only the project file. Standalone Go debug targets use their own directory. Direct .NET DLL launches follow the owning project unless a launch profile supplies a project explicitly. Text such as `${workspaceFolder}` inside the project file stays literal. For Go, use `Space Tt` to check pass or fail after debugging a test. The adapter can display a debug run as skipped.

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

## Try saved database profiles

Use this exercise with the current Neovim configuration, Linux, Python 3.9+, `psql` and `sqlite3`. Run from the copy of `examples/` you want to use. The generator prints five profiles with paths for this copy. It never reads passwords or writes your personal profiles. You can keep other databases in the same `Space Bp` file. Give each a unique name. Open **New query** under the desired connection in `Space Bb` to change targets. To use the same password source for the API, follow [step 4](#4-start-an-api-with-the-same-password-source).

### 1. Prepare the local files

After the first setup, run the following. Existing files are kept. For older copies, add `SHOP_DB_PASSWORD=shop_local` to each lab file that lacks it. Use this password only for the local exercise.

```sh
docker compose up -d --wait postgres
for dir in fastapi flask go dotnet/Shop; do
  test -e "$dir/.env" || (umask 077 && cp "$dir/.env.example" "$dir/.env")
done
python3 db/profiles.py file
```

### 2. Open the profiles in Neovim

1. Copy the printed JSON. Press `Space Bp` or run `:DBProfiles`. Replace the unsaved template, or merge the new entries into the existing object. Keep existing connections and avoid duplicate names. A moved checkout needs regenerated paths.
2. Save with `:w`, restart Neovim and press `Space Bb`. Select `lab-fastapi-file` with Enter, then **New query**. You can do this with the API stopped and `Space oe` off.
3. Press `i`, type `SELECT current_database();`, press Esc and then `Space S`. Expect `shop_fastapi`. Repeat in new queries for `lab-flask-file`, `lab-go-file` and `lab-dotnet-file`. Expect `shop_flask`, `shop_go` and `shop_dotnet`.
4. Open `lab-sqlite` and run `SELECT 6 * 7;`. Expect `42`. SQLite uses the ignored local file `db/practice.sqlite` and needs no password or container.

The saved file profile reads only the named key from its configured file on every client launch. `Space oe` controls project tasks and the optional temporary connection named by `DBUI_NAME` and `DBUI_URL`. Remove those two lines from your local file if you only want the saved profile. Direct URLs in this exercise contain a disposable password. Keep real credentials out of URLs and Git.

### 3. Try another password source

Replace `file` in the generator command with one of these options. Add only the desired entries to `Space Bp`, keep one `lab-sqlite` entry and restart the editor. Each generated name ends in the selected source.

| Option | Before opening the profile |
| --- | --- |
| `env` | For this demo only, start the editor with `SHOP_DB_PASSWORD=shop_local nvim`. For a private password use a hidden prompt in the main guide. |
| `keepass` | Enable KeePassXC Secret Service for a dedicated group. Run `secret-tool store --label="Inventory lab" nvim-db nvim-shop` and enter the demo password at the prompt. |
| `vault` | Authenticate the Vault CLI. Use an existing training record with a `password` field at `secret/nvim-shop` or change the path to your own training record. |

**Check access before opening Neovim.** For a remote Vault, set `VAULT_ADDR` to the verified HTTPS endpoint in your terminal. Set `VAULT_CACERT` for a private CA and `VAULT_NAMESPACE` if required. Run `vault status`, confirm the server is unsealed and use your organization's [Vault login method](https://developer.hashicorp.com/vault/docs/commands/login) with `-no-print`. For KeePassXC, unlock the database and verify the dedicated group is exposed through Secret Service. Run only the check for your selected provider. Keep the redirection so the password stays off screen.

```sh
# Vault
vault kv get -mount=secret -field=password nvim-shop >/dev/null && echo "Vault lookup OK"
```

```sh
# KeePassXC
secret-tool lookup nvim-db nvim-shop >/dev/null && echo "Secret Service lookup OK"
```

Launch `nvim` in the same shell after a successful check. Use `lab-fastapi-vault` or `lab-fastapi-keepass` for the first query. `Space oe` does not set the Vault server address. The full English and Persian guides in the configuration's `docs/` directory include private certificate setup, login options, MySQL and troubleshooting under section 8.

If an entry is missing, check `:messages` and the scheme spelling. If a password lookup fails, check the selected key, absolute file path or manager access. Avoid printing passwords to diagnose a connection. You can [query PostgreSQL](#query-postgresql-in-dadbod) with the API stopped.

### 4. Start an API with the same password source

Stop any server already running on the project's port. From `examples/`, choose **one** row after setting up the source above. For the terminal row in zsh, use `read -rs 'SHOP_DB_PASSWORD?Database password > '`, enter the demo password, then run `export SHOP_DB_PASSWORD` in the same shell. Run `unset SHOP_DB_PASSWORD` when finished.

| Source | FastAPI command | Where the password comes from |
| --- | --- | --- |
| File | `python3 db/run.py fastapi file` | `SHOP_DB_PASSWORD` in `fastapi/.env` |
| Terminal | `python3 db/run.py fastapi env` | The exported variable |
| KeePassXC | `python3 db/run.py fastapi keepass` | Secret Service attribute `nvim-db=nvim-shop` |
| Vault | `python3 db/run.py fastapi vault` | Field `password` at `secret/nvim-shop` |

In another terminal, run `curl -fsS http://127.0.0.1:8000/health`. Expect `database` to be `shop_fastapi`. For Flask, Go or .NET, replace `fastapi` with `flask`, `go` or `dotnet` and use port 5000, 8091 or 5180 respectively. Press Ctrl+C to stop the API.

`db/run.py` uses the same lab definitions as `db/profiles.py`. It reads the selected password once and passes it as `SHOP_DB_PASSWORD` to the local app and its child processes. File mode reads only that key. A missing password stops startup. The health request checks whether PostgreSQL accepts it. Restart after rotating the password. Keep the demo credentials local.

The launcher is separate from your private `Space Bp` file. Editing that file changes Dadbod only. Regular application launches and F5 use `SHOP_DB_PASSWORD` when provided and otherwise retain the original local demo default. They do not look up an external manager automatically.

### 5. Use separate manager entries for two databases

The lab databases share the PostgreSQL role `shop`. To practice separate lookups, create two training entries with the same demo password. For KeePassXC use `nvim-shop-fastapi` and `nvim-shop-flask` as the two `nvim-db` attributes. For Vault use `secret/nvim-shop-fastapi` and `secret/nvim-shop-flask`. Each Vault entry needs a `password` field.

```sh
python3 db/profiles.py keepass --separate
```

Keep just the FastAPI and Flask entries if those are the two you prepared. Update any existing entries with those names. Save in `Space Bp`, restart, and run `SELECT current_database(), current_user;` in a new query under each connection. Expect `shop_fastapi` and `shop_flask`, both as `shop`. To launch FastAPI with the same key, run `python3 db/run.py fastapi keepass --separate`. For Vault use `vault` in both commands.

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
