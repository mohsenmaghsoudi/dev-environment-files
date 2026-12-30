# Mohsen’s Neovim backend guide

Open this guide with `:BackendGuide`. Start Neovim in the project or solution directory. Press **Space** in normal mode and pause to see available shortcuts. Keys are case-sensitive. For example, `Space PF` means Space, uppercase P, uppercase F.

The [Persian PostgreSQL workshop](docs/backend-lab-fa.html) includes four runnable apps, numbered source lines, Kulala requests and a shortcut checklist. See [examples](examples/README.md) for the automated checks.

### Start the inventory examples

**First run** — Start Docker, then run these commands in a terminal. The shared setup prepares FastAPI, Flask, Go and .NET together. Check the [prerequisites and expected results](examples/README.md#first-run) before starting. On Linux, the script builds `Shop.slnx` before applying EF Core migrations with `--no-build` to avoid `MSB3552`.

```sh
cd ~/.config/nvim/examples
bash prepare.sh
```

**Check your Neovim configuration** — After setup succeeds, run `bash keys.sh` from the same directory. It checks plugin versions and project isolation, then runs the tests through Neovim. For the HTTP and debugger checks, follow the [full verification steps](examples/README.md#verify-the-configuration). Those checks write to the demo databases.

**Daily use** — Start PostgreSQL and open the project you want. For example, to work on FastAPI, run the following and press `Space PU` in Neovim. Clear the prefilled target with `Ctrl+u`, type `app.main:app` and press Enter.

```sh
cd ~/.config/nvim/examples
docker compose up -d --wait postgres
cd fastapi
nvim app/main.py
```

### Project selection and environments

- Pyright, the Python launcher and Neotest look for the closest Python project markers. In a repository with `backend/.venv` and `backend/app/main.py`, use `Space Pe` to check the interpreter. You can opt into stricter checking per project with `typeCheckingMode = "strict"` under `[tool.pyright]` in its `pyproject.toml`.
- Use `Space Gp` to switch between Go programs. In .NET, startup, NuGet and EF Core have separate targets. Try the [two project selection exercises](examples/README.md#switch-between-go-programs).
- Open Neovim normally. Exported variables work by default. `Space oe` now enables a trusted project file for Python commands, backend tasks, Go runs, Neotest, debugger launches and Dadbod. You can switch back without reopening Neovim. Stop and relaunch an existing server to apply the change.
- `Space ox` runs a command with this choice in any language. The [JavaScript exercise](examples/README.md#try-another-language) demonstrates the switch. `Space os` keeps its usual shell behavior.
- The [Persian guide](docs/neovim-fa.html#tasks) and [English guide](docs/neovim-en.html#tasks) explain both workflows. The [workshop](docs/backend-lab-fa.html#env) includes the updated templates and downloadable examples. All four APIs now show `SHOP_LABEL` in the `label` field of `GET /health`. If you have an older Go example, add `SHOP_LABEL=workshop` to `go/.env` if missing.
- The API check verifies the inherited label and database name. The shortcut check includes `Space ox`. The [debugger exercise](examples/README.md#verify-the-debugger-environment) checks both shell and file values through each API's health endpoint.

### Check the configuration without a database

Run these checks from the configuration root with the configured plugins, Git, Python 3 and Go. They use temporary projects to verify the environment switch, Dadbod, the command runner, Python roots, Go launches and .NET command targets. They need no database.

```sh
nvim --headless -i NONE -n "+luafile examples/isolation.lua"
nvim --headless -i NONE -n "+luafile tests/project_env.lua"
nvim --headless -i NONE -n "+luafile tests/backend_projects.lua"
nvim --clean -i NONE -n -l tests/db_profiles.lua
nvim --clean -i NONE -n -l tests/plugin_lock.lua
```

The isolation check includes running and debugging a Python test in a second Git project without a Python manifest. The project environment check switches between `Project.sqlite` and `project.sqlite` under the same Dadbod name. The lockfile check restores two different revisions in one session using local Git repositories.

### Keep plugin versions consistent

Keep `lazy-lock.json` with this configuration in Git. A fresh install checks out the recorded lazy.nvim commit, then Lazy installs missing plugins from the lockfile. Startup installation works on a temporary copy. It checks installed revisions against the original afterward and warns about differences. An existing checkout on a different commit cannot silently replace a pin during startup. Explicit Lazy commands can still write the real lockfile. The offline plugin test uses local Git repositories and exercises both behaviors.

- Run `:PluginCheck` to compare installed Git commits with the file on disk. It reports changed, missing or unlocked configured plugins, extra lockfile entries and installed directories Lazy marks as unused without fetching updates. Inspect unused entries in `:Lazy` before deciding whether to remove them. The check never deletes plugins. Local edits, Mason tools, parsers and project dependencies have separate versions.
- If a pull changes only `lazy-lock.json`, review local plugin edits and run `:Lazy restore`. It reads the current pins from disk on every restore. If the configuration also changed, restart Neovim **before** restoring to load the new plugin definitions. After restoring, restart and run `:PluginCheck`.
- To upgrade intentionally, run `:Lazy update`, restart, check `git diff -- lazy-lock.json` and run the [configuration checks](#check-the-configuration-without-a-database). Commit the tested lockfile with the matching configuration.

## 1. Find your files and settings

With two or more windows in a tab, press `Space tm` to move the active split into its own tab. This uses Neovim’s built-in `Ctrl+w` then `Shift+t`. Use `Space tf` to open the current file in another tab while keeping the original split. Switch tabs with `Space tn` and `Space tp`.

- `lua/mohsen/core/` contains general options, keymaps and automatic commands. Persistent undo keeps edit history after reopening a file. It is disabled for files named `.env` and `.env.*`.
- `lua/mohsen/plugins/` groups plugin settings under `editor`, `ui`, `git`, `ai`, `languages`, `lsp`, `debugging`, `testing` and `backend`. Each directory is registered in `lua/mohsen/lazy.lua`.
- `after/ftplugin/` contains Python and C# buffer shortcuts. `after/lsp/` contains language server settings. `lua/mohsen/utils/` contains interpreter, project and task helpers.
- The four older plugin backups are in `archive/`. Lazy ignores this directory. The active configuration keeps Tokyo Night, Telescope, Nvim-tree, nvim-cmp, nvim-dap-ui, Git and AI integrations.
- Debugging loads on a supported file type or a debug shortcut. The backend tools load as needed. Use `:PluginCheck` to verify their installed revisions.

Use `Space ff` for files, `Space fs` for text search and `Space fo` for the Aerial symbol outline. Use `gd` to jump to a definition, `gR` for references and `Space rn` to rename. `Space rs` now calls the native Neovim 0.12 command `:lsp restart`.

## 2. Run Python, Flask and FastAPI

1. Open a Python file. Press `Space Pe` to see the interpreter. Use `Space Pv` to select another one. Background launches keep the source project’s selected interpreter when you switch projects. Selecting an interpreter leaves terminal variables unchanged. Explicitly deactivating it or revisiting a deactivated buffer can clear `VIRTUAL_ENV` and `CONDA_PREFIX` inside Neovim.
2. The resolver checks the active project selection, then local `.venv/bin/python` and `venv/bin/python`, then an inherited virtual environment or Conda environment. Regular runs fall back to Python 3. Neotest can also discover Poetry, Pipenv and uv environments when its target is Neovim's process working directory. For a different project with an external environment, select its interpreter with `Space Pv`. Pyright uses the project interpreter when available.
3. Use `Space Pr` to run a file and `Space Pi` for a REPL. `Space Po` organizes imports and `Space Pf` applies Ruff fixes. Ruff still formats on save and reads project settings, including `pyproject.toml`.
4. Press `Space PF` for Flask or `Space PU` for FastAPI through Uvicorn. Enter the import target, such as `app`, `app:create_app()` or `main:app`. The selection is remembered for that project during this session. Development runs reload on changes.
5. For debugging, stop the development server first. Set a breakpoint with F9 and press F5. Choose **Flask** or **FastAPI (Uvicorn)**. Debug runs disable automatic reloading to keep breakpoints in one process. Enable the project file with `Space oe` before starting a new debug session.
6. Jinja highlighting works for `.jinja`, `.jinja2`, `.j2` and HTML under a `templates/` directory. The latter files use the Jinja file type, so the HTML Prettier rule skips them. Inspect detection with `:set ft?` or use `:set ft=html` for plain HTML.

Install the framework and test packages you use inside the project environment. FastAPI launch requires Uvicorn. The editor does not install dependencies into your application.

## 3. Test an API

Create a `requests.http` file or press `Space Hb` for a scratchpad. Change the port and route to match your server.

```http
GET http://127.0.0.1:8000/docs

###
GET http://127.0.0.1:5000/
```

Put the cursor inside a request and press `Space Hs` to send it. Use `Space Hr` to repeat the previous request, `Space Hq` to close the response and `Space Ha` to send every request in the file. In Kulala 5.3.4, running `Space Hq` from the saved HTTP buffer also closes that buffer. Reopen it with `:e requests.http`. Check the target and any write operations before sending a collection.

Kulala is pinned to 5.3.4 for its curl-based implementation. The H group keeps `Space R` available for your existing substitute-to-end-of-line action.

## 4. Use Go

- Go files keep tab indentation and run goimports and gofumpt on save. For `go.mod` and `go.work`, Conform now delegates formatting to gopls. `Space mp` formats manually.
- golangci-lint runs on save or with `Space ll`. Its built-in nvim-lint adapter handles the installed CLI version and exit codes. gopls still provides live diagnostics. Some checks can overlap.
- `Space Gp` lists runnable packages in the current module. Pick `./cmd/api` or `./cmd/worker`. Run and build remember your choice per module until you change it or exit. A single main package is automatic. With no main package, build uses `go build ./...`. F5 still uses its own debug target.
- `Space Gr` runs, `Space Gb` builds executables under `bin/` (for example `bin/api` for `./api` or `./cmd/api`), `Space Gt` tests the package and `Space GT` tests the function. `Space Gc` runs go.nvim coverage and `Space GC` clears its signs.
- `Space Gw` opens the nearest go.work. `Space GM` downloads module dependencies and `Space Gm` runs tidy. Review module changes after tidy.
- `Space Gaj`, `Space Gad` and `Space Gax` add JSON, database and XML tags. `Space Grt` removes tags. `Space Gh` toggles type hints.

## 5. Build and debug C# and .NET

Roslyn starts a dedicated language server over standard input and output (`--stdio`) to avoid shared daemon connection timeouts. Multiple editor instances may use more memory. Use `:checkhealth vim.lsp` to check the client after opening a C# file.

1. Open a C# file. The editor uses the closest project by default. In a multi-project solution press `Space Cp` to choose a startup project. It searches under the solution or repository root and remembers the selection for this session.
2. Use `Space CB` to build, `Space Cr` to run or `Space Cw` to watch. These commands start Overseer tasks in the project directory.
3. Use `Space Cl` (lowercase L) to select a **Project** profile from `Properties/launchSettings.json`. The file must contain valid JSON. The launcher passes the working directory, command-line arguments, environment variables and application URL. IIS Express and Docker profiles have separate launchers and are skipped.
4. F5 still offers console launch, ASP.NET Core launch and attach. Debug builds search for runnable DLLs under `bin/Debug`. Choose the intended DLL if several builds exist.
5. `Space Cn` lists, adds or removes NuGet packages for the project nearest the current file. Check the path in the prompt. If several projects share the folder, choose one first. The startup selection stays unchanged. Add and remove change the project. `Space Ch` toggles hints, `Space CL` runs CodeLens and `Space Cs` restarts Roslyn.

Mason skips automatic activation of `roslyn_ls` because roslyn.nvim already starts `roslyn`. CodeLens uses Neovim’s buffer-local enable API. Mason now provisions the Roslyn server and, on Linux, netcoredbg. CSharpier still formats C# on save.

## 6. Run tests and inspect coverage

| Shortcut | Action |
| --- | --- |
| Space Tt / Space TT | Run nearest test / current test file |
| Space Ta / Space Tl | Run tests under the working directory / rerun last |
| Space Td / Space TS | Debug nearest / stop tests |
| Space Ts / Space To | Toggle summary / open output |
| Space Pn | Run the exact nearest Python test through Neotest |
| Space Pt / Space Pa | Run pytest directly for this file / project |
| Space PC | Run pytest with pytest-cov and generate coverage.lcov |
| Space Tc / Space TC | Load coverage signs / show summary |
| Space Tv | Toggle nvim-coverage signs |

For a Python file without a Python project marker, Neotest uses its Git root or, outside Git, the file's directory. The test interpreter, working directory and enabled `.env` follow that same root. Use `Space TT` for the open file when `:pwd` points elsewhere. `Space Ta` targets the working directory.

For Python, wait for `Space PC` to finish, return to a source file and press `Space Tc`. For Go, the shared coverage viewer reads `coverage.out` generated by `go test -coverprofile=coverage.out ./...` from the module root. The separate `Space Gc` command uses go.nvim’s own coverage display. For an existing .NET LCOV report use `:CoverageLoadLcov path/to/report.info` followed by `:CoverageShow`.

F9 toggles a breakpoint. F5 continues, F10 steps over, F11 steps into and Shift-F11 steps out. `Space du` toggles the debugger UI and `Space dq` terminates debugging.

## 7. Manage tasks and environment variables

### Switch projects in one session

`Space oe` is independent for each project root. [Try two projects](examples/README.md#check-two-projects-in-one-session) without a database. Shell exports are shared by every child process, so start Neovim from a neutral shell and keep project secrets in each trusted local file. Applications that load dotenv themselves can still read files independently.

| Launch | How the editor chooses the environment |
| --- | --- |
| Python, FastAPI, Flask | The program or module project supplies the interpreter and enabled file. `Space Pm`, `Space Pc` and doctest use the source project even when `:pwd` points elsewhere. Inline `env` overrides an explicit `envFile`, which overrides enabled project values. An explicit file is read even with `Space oe` off. Use `NAME=` to clear a project value. A relative `envFile` follows the effective launch directory, including an assigned module directory. For a program with a relative `envFile` and no `cwd`, Neovim passes `:pwd` explicitly to debugpy so both use the same directory. |
| Go | The closest `go.mod` or `go.work` sets the root. A standalone debug target uses its own directory. |
| .NET | A selected launch profile owns its environment. A direct DLL launch uses the project containing the DLL, falling back to its directory. |
| Other commands | `Space ox` shows the directory and source before running. A nested package with its own manifest gets its own toggle. |


Choose how to supply variables in the [inventory examples](examples/README.md#load-a-project-env) or follow the [Persian walkthrough](docs/neovim-fa.html#tasks).

- **Shell** — Export the variables before opening Neovim. Run the normal launcher. No file or toggle is required.
- **Project file** — Open the source file normally and press `Space oe` once. The trusted project `.env` overrides matching shell values for new Python runs, `Space PU`, `Space PF`, pytest coverage, .NET tasks, migrations, `Space Gr` and `Space Gb`. Press it again to return to inherited values. Stop and launch the server again after a change.
- Reopen `Space Bb` from the source file after switching projects or editing an enabled `.env`. Dadbod keeps shell and saved connections. The project name gets a `(.env)` suffix alongside a shell connection. Even with the same `DBUI_NAME`, changing `DBUI_URL` from `/SHOP` to `/shop` refreshes the drawer. Choose **New query** for the new target. Existing SQL buffers retain their original connection.
- Use one `KEY=value` per line with optional quotes. The loader never executes shell expressions, expands references or changes Neovim’s global environment. Explicit debugger environment values take precedence. A framework can also load its own files.
- `Space or` runs a discovered task. `Space os` runs a shell command. `Space ot` toggles the Overseer task list. Press Enter on a task to stop it. Use this for `Space Gr` in both modes.
- JSON and YAML get schema completion and validation through SchemaStore. The schema catalog loads when the corresponding language server starts.

### Run another language with the same variables

`Space oe` chooses the environment for this project. **Space ox** runs a command with that choice. It works with any installed runtime or build tool. The prompt shows the working directory and either `[shell]` or `[.env]`. Press Esc to cancel if the directory is wrong. Commands run in a shell, so only enter commands you trust.

| Project | Start | Read the value in code |
| --- | --- | --- |
| Python / FastAPI / Flask | `Space Pr` / `Space PU` / `Space PF` | `os.getenv("SHOP_LABEL", "local")` |
| Go | `Space Gr` | `os.LookupEnv("SHOP_LABEL")` |
| C# / .NET | `Space Cr` | `Environment.GetEnvironmentVariable("SHOP_LABEL")` |
| JavaScript | `Space ox`, then `node main.js` | `process.env.SHOP_LABEL` |
| Other languages | `Space ox`, then the project's normal command, e.g. `cargo run` or `php index.php` | Read the process environment in your program |

Try the [Node.js exercise](examples/README.md#try-another-language) or enter `printenv SHOP_LABEL` at the `Space ox` prompt in any sample. Use the source window. For .NET put the file beside the selected project file. For other languages the command looks up the nearest project marker such as `.env`, `.env.example`, `package.json`, `Cargo.toml` or `.git`, falling back to the file's directory.

### Test and debug with the same variables

- Enable `Space oe` in the source file before `Space Tt`, `Space Ta`, `Space Td` or a new F5 launch. This covers Python, Go and .NET with VSTest. To change the environment while debugging, terminate with `Space dq`, return to the source file, toggle `Space oe` and start a fresh session with F5. If you only edited the enabled file, skip the toggle. An adapter's in-place restart can reuse the previous process environment. Attach sessions keep the target's existing environment. New launches resolve dynamic paths and debugger placeholders before reading the target project's enabled file. Relative program paths use the configured `cwd` or Neovim's working directory (`:pwd`). For example, when debugging `main.py` from project B with project A open, the launch uses B's enabled file. Values such as `${workspaceFolder}` in that file stay literal. Explicit launch variables take priority.
- In .NET select `Shop/Shop.csproj` with `Space Cp` and enable `Shop/.env`. VSTest prefers an enabled test project file and otherwise uses the explicitly selected startup project's enabled file. After the build, the adapter uses Python 3 to merge values into a private temporary runsettings file when dispatching each test run. Explicit settings win. The temporary file is removed on completion, failure or cancellation. The cleanup timer starts at dispatch and removes the file even if VSTest stalls before returning a process. It leaves long tests and paused debuggers running. Neovim checks again on normal exit. This integration is specific to VSTest and does not cover Microsoft.Testing.Platform.
- For Go tests use Neotest. The go.nvim test commands have separate settings. The installed Go adapter can report a debug run as skipped. Use `Space Tt` for a test result.

The toggle also applies to the dedicated Python terminal and backend task shortcuts. It leaves Neovim itself, `:terminal`, `Space os`, language servers and Kulala requests unchanged. Those tools can have their own loaders. To share variables with all child processes, export them before opening Neovim. Keep secrets out of commands, output and Git.

## 8. Connect to databases and manage migrations

Use `Space Bb` to toggle Dadbod UI, `Space Ba` to add a connection and `Space Bf` to locate the active SQL buffer. SQL completion is available with nvim-cmp. Install the matching database client, such as `psql` for PostgreSQL.

Open the connection with Enter, choose **New query**, then press `i` and type `SELECT current_database();`. Press Esc, then `Space S` (uppercase S) to execute the buffer. With multiple statements, select just the intended lines with `V` and the movement keys before pressing `Space S`. **Saving can execute the entire buffer**, including writes. See the [Persian SQL lesson](docs/neovim-fa.html#database) for the read-only exercises and the [project guide](examples/README.md#query-postgresql-in-dadbod) for troubleshooting.

### Choose a database and password source

Follow the [Persian walkthrough](docs/neovim-fa.html#password-lab) or [choose a project and password source in the workshop](docs/backend-lab-fa.html#profiles). The examples cover a local file, terminal exports, KeePassXC and Vault. After preparing a source, you can [run the API with that source](examples/README.md#4-start-an-api-with-the-same-password-source) and verify its database with `/health`. Dadbod and the application connect independently.

**Try the updated examples** with [the five-profile exercise](examples/README.md#try-saved-database-profiles). From `examples/`, run `python3 db/profiles.py file` to print four PostgreSQL profiles and one SQLite profile. The generated paths point to the current copy, including when you extract the ZIP elsewhere. You can use the examples in this checkout directly. Existing `.env` files are preserved. For file profiles, add the missing demo key `SHOP_DB_PASSWORD=shop_local` to each lab file you use.

1. Install the database CLI. Use `Space Ba` for any installed Dadbod adapter with native authentication, or `Space Bp` (`:DBProfiles`) to open your private `stdpath("data")/db-profiles.json` template. Old `mysql-profiles.json` entries still load. Edit those with `:DBProfiles!`. Use unique names across both files.
2. Keep the entries you need, edit their password-free URLs and choose one source per entry. Save with `:w` and restart Neovim. The sources below are interchangeable across supported clients.
3. Press `Space Bb`, select the profile, press Enter, then choose **New query**. Try `SELECT 1;` with `Space S` on a SQL database or `PING` on Redis. Check the target before writing.

```json
{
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
}
```

| Source | Setup |
| --- | --- |
| Terminal | In zsh run the commands below. The password stays out of command history. Neovim and its children inherit the variable. |
| File | Add `SHOP_DB_PASSWORD` to a trusted, gitignored file with mode `600`. Use an absolute path or `~/`. Put one `KEY=value` per line. Matching outer quotes are removed. A missing file or key fails the connection. |
| KeePassXC | Enable [Secret Service integration](https://keepassxc.org/docs/KeePassXC_UserGuide) for a dedicated group. With that service active, run `secret-tool store --label="Shop database" nvim-db shop` and enter the password at the prompt. The lookup uses the attribute `nvim-db=shop`. |
| Vault | Authenticate the Vault CLI. For `secret/shop`, the helper reads the `password` field at path `shop` on the `secret` KV mount with [vault kv get](https://developer.hashicorp.com/vault/docs/commands/kv/get). |

```zsh
read -rs 'SHOP_DB_PASSWORD?Database password > '
print
SHOP_DB_PASSWORD="$SHOP_DB_PASSWORD" nvim
unset SHOP_DB_PASSWORD
```

Profiles are for Dadbod. A file profile reads the specified file on every client launch, independent of the current project and `Space oe`. The usual `DBUI_NAME` and `DBUI_URL` workflow still works with shell exports or `Space oe` for a project. Passwords in direct URLs can appear in history or process arguments. Keep real passwords out of URLs, JSON and Git.

Password profiles require Linux and Python 3.9+. Use `scheme://user@host:port/database` with a simple hostname or IPv4 address. The port is optional. For Redis use a database number. The helper uses a private in-memory file for PostgreSQL and MySQL/MariaDB, and client environment variables for SQL Server, Redis/Rediss, ClickHouse and Snowflake (SnowSQL). For another native Dadbod adapter that accepts a password environment variable, add `"password_env": "CLIENT_PASSWORD"` using the variable its CLI actually reads. The name must end in `PASSWORD`, `_PWD` or `_TOKEN`. Clients with different login requirements need their native authentication. URL-only entries like SQLite use Dadbod directly.

If a profile is missing, check `:messages`, unique names, JSON syntax and URL spelling. A mistyped adapter such as `postgre` is skipped so the other profiles can open. Use `postgresql` or `postgres`. For PostgreSQL with server identity verification, append `?sslmode=verify-full` and configure the trusted certificate in the client.

### Use several databases in one session

In `Space Bp`, use one JSON object with a unique name per connection. Each entry has its own URL and optional credential source. Use distinct Vault paths or KeePassXC attributes for different accounts. Choose a connection in `Space Bb` and open **New query** each time you switch. An existing query keeps its original target. No global database switch is needed.

```json
{
  "sales": {"url": "postgresql://app@127.0.0.1:5432/sales", "vault": "secret/sales"},
  "catalog": {"url": "mysql://app@127.0.0.1:3306/catalog", "keepass": "catalog"},
  "stock": {"url": "mariadb://app@127.0.0.1:3307/stock", "env": "STOCK_PASSWORD"},
  "orders": {"url": "sqlserver://app@127.0.0.1:1433/orders", "vault": "secret/orders"},
  "cache": {"url": "redis://127.0.0.1:6379/0", "env": "CACHE_PASSWORD", "file": "~/Projects/cache/.env"},
  "secure-cache": {"url": "rediss://app@cache.example.org:6380/1", "keepass": "secure-cache"},
  "reports": {"url": "clickhouse://app@127.0.0.1:9000/reports", "vault": "secret/reports"},
  "warehouse": {"url": "snowflake://app@myaccount/analytics", "keepass": "warehouse"},
  "notes": {"url": "sqlite:///tmp/notes.sqlite"},
  "analytics": {"url": "duckdb:///tmp/analytics.duckdb"},
  "events": {"url": "mongodb://127.0.0.1:27017/events"}
}
```

These are independent examples. Keep only the entries you need and replace their addresses and references. All eight built-in password schemes can use any of the four sources. URL-only profiles delegate login to the installed Dadbod adapter and client. For another engine, run `:Lazy load vim-dadbod`, then `:echo join(uniq(sort(db#adapter#schemes())), ', ')`. Install the corresponding client. Use native authentication when that client has no supported way to receive a separate password.

### Connect to a remote password server

The database URL selects the database server. For a remote HashiCorp Vault, the Vault CLI uses the settings inherited from the shell that starts Neovim. The project toggle `Space oe` and a profile's `file` option do not configure this CLI. Use the [English walkthrough](docs/neovim-en.html#external-passwords) or [Persian walkthrough](docs/neovim-fa.html#external-passwords) for private CAs, namespaces, KeePassXC, multiple databases and failure checks.

1. Install the [Vault CLI](https://developer.hashicorp.com/vault/install). Confirm the trusted HTTPS address, authentication method, KV mount and read permissions with the administrator. Start in a fresh shell without an old `VAULT_TOKEN`. Replace the example address before running anything. For a private CA or a required namespace, configure [`VAULT_CACERT` and `VAULT_NAMESPACE`](https://developer.hashicorp.com/vault/docs/commands) before checking status. Keep certificate verification enabled.
2. Run `vault status` and confirm the server is unsealed. Use the [login method](https://developer.hashicorp.com/vault/docs/commands/login) for your organization. The example uses OIDC at the default auth mount. For token login use `vault login -no-print` instead and enter the token at the prompt. Login uses the configured token helper. Keep tokens out of the profile and project files.

```sh
export VAULT_ADDR='https://vault.example.org:8200'
vault status
```

3. After verifying the server, sign in and check an existing training record. The example reads the field `password` on mount `secret` at path `nvim-shop`. Keep the output redirection to avoid displaying the password.

```sh
vault login -no-print -method=oidc
vault kv get -mount=secret -field=password nvim-shop >/dev/null && echo "Vault lookup OK"
```

4. Once the check succeeds, run `python3 examples/db/profiles.py vault` from this checkout. Launch `nvim` in the same terminal, merge the generated entries using `Space Bp`, save and reopen the editor. In `Space Bb`, choose `lab-fastapi-vault` → **New query**. Run `SELECT current_database();` with `Space S` and expect `shop_fastapi` when the lab container is running. For a different database, change the profile URL and the KV reference together. This integration reads a static field from Vault KV.
5. For a local KeePassXC database, follow the [Secret Service steps](docs/neovim-en.html#keepassxc) instead. Verify a prepared lab entry with `secret-tool lookup nvim-db nvim-shop >/dev/null && echo "Secret Service lookup OK"` and generate profiles using `keepass`.

### Migrations

- `Space PM` opens the Alembic menu in the Python project. It supports current revision, history, autogenerated revisions and upgrade to head. The environment needs Alembic and the project needs its migration configuration.
- `Space CM` asks for the EF Core migration target and startup project when several projects exist. Choose the project containing the migrations first, then the app that provides configuration. The command passes both `--project` and `--startup-project` and runs in the startup directory with its enabled environment. A single project fills both roles automatically. The choice made with `Space Cp` stays unchanged. It supports listing migrations, adding a migration and updating the database. It requires a working `dotnet ef` project or global tool.
- Review generated migrations and verify the configured database. The menus ask for confirmation before applying updates.

## 9. Inspect or maintain the setup

After changing examples, review and stage new demo files, then run `python3 scripts/refresh_workshop.py` from the configuration root. It updates the source previews and embedded ZIP in the Persian workshop. Run `python3 scripts/refresh_workshop.py --check` to detect stale copies. The script packages tracked example paths and files named in the preview lists. Review those paths for private data before sharing.

Use `:checkhealth vim.lsp` to see attached servers, `:ConformInfo` to see formatters, `:Mason` to inspect tools and `:Lazy profile` to inspect startup. The automatic install list no longer requests Prisma, Svelte, GraphQL, Helm or Ansible servers. Existing installations are preserved. To restore one to the provisioning list, edit `lua/mohsen/plugins/lsp/mason.lua`.

See [plugin versions](#keep-plugin-versions-consistent) for installation, updates and restoration. For a rollback of the full configuration, restore your saved folder including its matching lockfile, then restart Neovim.
