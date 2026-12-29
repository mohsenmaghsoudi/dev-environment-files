# Mohsen’s Neovim backend guide

Open this guide with `:BackendGuide`. Start Neovim in the project or solution directory. Press **Space** in normal mode and pause to see available shortcuts. Keys are case-sensitive. For example, `Space PF` means Space, uppercase P, uppercase F.

The [Persian PostgreSQL workshop](docs/backend-lab-fa.html) includes four runnable apps, numbered source lines, Kulala requests and a shortcut checklist. See [examples](examples/README.md) for the automated checks.

### What changed for project environments

- Open Neovim normally. Exported variables work by default. `Space oe` now enables a trusted project file for Python commands, backend tasks, Go runs and Dadbod. You can switch back without reopening Neovim. Stop and relaunch an existing server to apply the change.
- `Space ox` runs a command with this choice in any language. The [JavaScript exercise](examples/README.md#try-another-language) demonstrates the switch. `Space os` keeps its usual shell behavior.
- The [Persian guide](docs/neovim-fa.html#tasks) and [English guide](docs/neovim-en.html#tasks) explain both workflows. The [workshop](docs/backend-lab-fa.html#env) includes the updated templates and downloadable examples. All four APIs now show `SHOP_LABEL` in the `label` field of `GET /health`. If you have an older Go example, add `SHOP_LABEL=workshop` to `go/.env` if missing.
- The API check verifies the inherited label and database name. The shortcut check includes `Space ox`. The debugger exercise follows the updated Go lines and gives Python's debugger time to finish pending requests before shutdown.

To check the environment toggle, Dadbod refresh and command runner in temporary projects, run this from the configuration root. This check needs the configured Neovim plugins and does not require PostgreSQL.

```sh
nvim --headless -i NONE -n "+luafile tests/project_env.lua"
```

## 1. Find your files and settings

With two or more windows in a tab, press `Space tm` to move the active split into its own tab. This uses Neovim’s built-in `Ctrl+w` then `Shift+t`. Use `Space tf` to open the current file in another tab while keeping the original split. Switch tabs with `Space tn` and `Space tp`.

- `lua/mohsen/core/` contains general options, keymaps and automatic commands. Persistent undo keeps edit history after reopening a file. It is disabled for files named `.env` and `.env.*`.
- `lua/mohsen/plugins/` groups plugin settings under `editor`, `ui`, `git`, `ai`, `languages`, `lsp`, `debugging`, `testing` and `backend`. Each directory is registered in `lua/mohsen/lazy.lua`.
- `after/ftplugin/` contains Python and C# buffer shortcuts. `after/lsp/` contains language server settings. `lua/mohsen/utils/` contains interpreter, project and task helpers.
- The four older plugin backups are in `archive/`. Lazy ignores this directory. The active configuration keeps Tokyo Night, Telescope, Nvim-tree, nvim-cmp, nvim-dap-ui, Git and AI integrations.
- Debugging loads on a supported file type or a debug shortcut. The backend tools load as needed. The lockfile records eight new plugins alongside the existing versions.

Use `Space ff` for files, `Space fs` for text search and `Space fo` for the Aerial symbol outline. Use `gd` to jump to a definition, `gR` for references and `Space rn` to rename. `Space rs` now calls the native Neovim 0.12 command `:lsp restart`.

## 2. Run Python, Flask and FastAPI

1. Open a Python file. Press `Space Pe` to see the interpreter. Use `Space Pv` to select another one.
2. The resolver checks the active project selection, then local `.venv/bin/python` and `venv/bin/python`, then an inherited virtual environment or Conda environment. Regular runs fall back to Python 3. Neotest retains its own fallback discovery for Poetry, Pipenv and uv. Pyright uses the project interpreter when available.
3. Use `Space Pr` to run a file and `Space Pi` for a REPL. `Space Po` organizes imports and `Space Pf` applies Ruff fixes. Ruff still formats on save and reads project settings, including `pyproject.toml`.
4. Press `Space PF` for Flask or `Space PU` for FastAPI through Uvicorn. Enter the import target, such as `app`, `app:create_app()` or `main:app`. The selection is remembered for that project during this session. Development runs reload on changes.
5. For debugging, stop the development server first. Set a breakpoint with F9 and press F5. Choose **Flask** or **FastAPI (Uvicorn)**. Debug runs disable automatic reloading to keep breakpoints in one process. These profiles use dap-python’s project `.env` support.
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
- `Space Gr` runs, `Space Gb` builds, `Space Gt` tests the package and `Space GT` tests the function. `Space Gc` runs go.nvim coverage and `Space GC` clears its signs.
- `Space Gw` opens the nearest go.work. `Space GM` downloads module dependencies and `Space Gm` runs tidy. Review module changes after tidy.
- `Space Gaj`, `Space Gad` and `Space Gax` add JSON, database and XML tags. `Space Grt` removes tags. `Space Gh` toggles type hints.

## 5. Build and debug C# and .NET

1. Open a C# file. The editor uses the closest project by default. In a multi-project solution press `Space Cp` to choose a startup project. It searches under the solution or repository root and remembers the selection for this session.
2. Use `Space CB` to build, `Space Cr` to run or `Space Cw` to watch. These commands start Overseer tasks in the project directory.
3. Use `Space Cl` (lowercase L) to select a **Project** profile from `Properties/launchSettings.json`. The file must contain valid JSON. The launcher passes the working directory, command-line arguments, environment variables and application URL. IIS Express and Docker profiles have separate launchers and are skipped.
4. F5 still offers console launch, ASP.NET Core launch and attach. Debug builds search for runnable DLLs under `bin/Debug`. Choose the intended DLL if several builds exist.
5. `Space Cn` lists, adds or removes NuGet packages. Add and remove change the project. `Space Ch` toggles hints, `Space CL` runs CodeLens and `Space Cs` restarts Roslyn.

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

For Python, wait for `Space PC` to finish, return to a source file and press `Space Tc`. For Go, the shared coverage viewer reads `coverage.out` generated by `go test -coverprofile=coverage.out ./...` from the module root. The separate `Space Gc` command uses go.nvim’s own coverage display. For an existing .NET LCOV report use `:CoverageLoadLcov path/to/report.info` followed by `:CoverageShow`.

F9 toggles a breakpoint. F5 continues, F10 steps over, F11 steps into and Shift-F11 steps out. `Space du` toggles the debugger UI and `Space dq` terminates debugging.

## 7. Manage tasks and environment variables

Choose how to supply variables in the [inventory examples](examples/README.md#load-a-project-env) or follow the [Persian walkthrough](docs/neovim-fa.html#tasks).

- **Shell** — Export the variables before opening Neovim. Run the normal launcher. No file or toggle is required.
- **Project file** — Open the source file normally and press `Space oe` once. The trusted project `.env` overrides matching shell values for new Python runs, `Space PU`, `Space PF`, pytest coverage, .NET tasks, migrations and `Space Gr`. Press it again to return to inherited values. Stop and launch the server again after a change.
- Open `Space Bb` from the source file. Dadbod keeps shell and saved connections. If a separate project connection is available alongside a shell connection, the project name ends in `(.env)`. Open a new query after switching.
- Use one `KEY=value` per line with optional quotes. The loader never executes shell expressions, expands references or changes Neovim’s global environment. Generic shell tasks and debuggers have their own settings. A framework can also load its own files.
- `Space or` runs a discovered task. `Space os` runs a shell command. `Space ot` toggles the Overseer task list. Press Enter on a task to stop it. Go uses Overseer with the file enabled and `:GoStop` for the default GoRun launcher.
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

The toggle also applies to the dedicated Python terminal and backend task shortcuts. It does not inject values into Neovim itself, `:terminal`, `Space os`, Neotest, debuggers, language servers or Kulala requests. Those tools can have their own loaders. To share variables with all child processes, export them before opening Neovim. Keep secrets out of commands, output and Git.

## 8. Connect to databases and manage migrations

Use `Space Bb` to toggle Dadbod UI, `Space Ba` to add a connection and `Space Bf` to locate the active SQL buffer. SQL completion is available with nvim-cmp. Install the matching database client, such as `psql` for PostgreSQL.

Open the connection with Enter, choose **New query**, then press `i` and type `SELECT current_database();`. Press Esc, then `Space S` (uppercase S) to execute the buffer. With multiple statements, select just the intended lines with `V` and the movement keys before pressing `Space S`. **Saving can execute the entire buffer**, including writes. See the [Persian SQL lesson](docs/neovim-fa.html#database) for the read-only exercises and the [project guide](examples/README.md#query-postgresql-in-dadbod) for troubleshooting.

- `Space PM` opens the Alembic menu in the Python project. It supports current revision, history, autogenerated revisions and upgrade to head. The environment needs Alembic and the project needs its migration configuration.
- `Space CM` opens the EF Core menu in the selected project. It supports listing migrations, adding a migration and updating the database. It requires a working `dotnet ef` project or global tool.
- Review generated migrations and verify the configured database. The menus ask for confirmation before applying updates.

## 9. Inspect or maintain the setup

Use `:checkhealth vim.lsp` to see attached servers, `:ConformInfo` to see formatters, `:Mason` to inspect tools and `:Lazy profile` to inspect startup. The automatic install list no longer requests Prisma, Svelte, GraphQL, Helm or Ansible servers. Existing installations are preserved. To restore one to the provisioning list, edit `lua/mohsen/plugins/lsp/mason.lua`.

Use `:Lazy restore` to restore plugin versions from the lockfile on a new installation. For a rollback of the full configuration, restore your saved folder including its matching lockfile, then restart Neovim.
