# Neovim inventory lab

Open ../docs/backend-lab-fa.html in a browser for the Persian walkthrough. Run these commands from this directory. The scripts expect Docker Compose v2, uv, Python 3, Go 1.24+, .NET SDK 10.0.4xx or newer 10.x, Neovim with this configuration and its language tools, curl and psql.

```sh
bash prepare.sh
bash keys.sh
python3 check.py
bash debug.sh
```

Preparation starts one local PostgreSQL 16 container, installs project dependencies, applies the Python and .NET baselines and runs three stock tests per app with coverage. The initialization SQL runs only on the first start with a new volume. Keep the sample credentials local. All four databases share a demonstration account. The separate database names prevent accidental row collisions. The account can access all four databases.

The mapping check loads a test file in each project, checks Normal-mode mappings and completion configuration, then runs Space Ta and verifies that Space tm moves the test file into its own tab while requests.http stays behind. The API check requires the four ports to be free. It starts and stops its own servers, drives Kulala through Neovim, checks 16 responses per server and reads the rows back inside the container. It overwrites inventory ID 1 and removes ID 2. Use the supplied disposable databases only. The debugger check starts each application with the configured debugger, sends a Kulala PUT and checks the four expected stop lines and the final response. The HTML lists manual checks separately.

| Directory | Entry | Start in Neovim | Port | Database |
| --- | --- | --- | --- | --- |
| fastapi | app/main.py | Space PU then app.main:app | 8000 | shop_fastapi |
| flask | app.py | Space PF then app | 5000 | shop_flask |
| go | main.go | Space Gr | 8091 | shop_go |
| dotnet | Shop/Program.cs | Space Cp then Shop/Shop.csproj, Space Cr | 5180 | shop_dotnet |

Start Neovim in the selected directory. Open requests.http and press Space Ha. Run errors.http one request at a time with Space Hs. Stop the development server before starting the debugger. The stock rule maps 0 to empty, 1–4 to low, and 5 or more to ready. Negative input returns HTTP 422.

From this directory, run `docker compose stop postgres` to stop the server while retaining data. Run `docker compose up -d --wait postgres` to resume.

## Load a project .env

Each project includes a template with local demo values. From `examples/`, pick one directory below. Copy the template once, keeping any existing file. For example, in FastAPI run

```sh
cd fastapi
test -e .env || cp .env.example .env
uv run --no-project --env-file .env -- nvim app/main.py
```

| Working directory | Template → local file | Launch with the file |
| --- | --- | --- |
| fastapi | `.env.example` → `.env` | `uv run --no-project --env-file .env -- nvim app/main.py` |
| flask | `.env.example` → `.env` | `uv run --no-project --env-file .env -- nvim app.py` |
| go | `.env.example` → `.env` | `uv run --no-project --env-file .env -- nvim main.go` |
| dotnet | `Shop/.env.example` → `Shop/.env` | `uv run --no-project --env-file Shop/.env -- nvim Shop/Program.cs` |

This uses uv as the environment loader for Neovim and its child processes. Only load trusted files. Keep private values out of the committed templates. The examples ignore `.env`. If you already have one, merge the missing keys manually. If an earlier export points to another project, run `unset DBUI_NAME DBUI_URL SHOP_LABEL` in the terminal before launching again.

- `DBUI_NAME` labels the connection. `DBUI_URL` supplies the PostgreSQL URL to Dadbod. The apps and migrations still use their own configured connections.
- `SHOP_LABEL=workshop` changes the label returned by `GET /health` in Python and .NET. Go returns the database name only. Restart the editor with the command above after changing inherited values.
- To try just the task loader, start plain Neovim in a fresh terminal. In a Python or C# buffer, press `Space oe`, then launch the service from the table above. Run line 2 of `requests.http` with `Space Hs`. After stopping the service via `Space ot`, toggle `Space oe` off and restart. Without an inherited label, the result returns to `local`. This toggle applies to future backend tasks in this session. It does not update the Dadbod panel or GoRun.

## Query PostgreSQL in Dadbod

1. Check `:echo $DBUI_NAME`. If the result is blank or the panel says **No connections**, check the file path with `:pwd` and reopen Neovim using the matching command above. The database container must be running. The API can be stopped.
2. Press `Space Bb`, highlight the connection with `j` or `k` and press Enter. Choose **New query**. To browse rows instead, expand **Schemas → public → inventory → List**, then press `Space S` in the SQL buffer.
3. Press `i`, paste the following SQL, then press Esc.

```sql
SELECT current_database();
SELECT id, name, quantity FROM inventory ORDER BY id;
SELECT COUNT(*) AS total FROM inventory;
```

4. Press `Space S` for all statements. Return to the SQL window with `Ctrl+w w` if needed. Move to line 3 with `3G`, press `V` and then `Space S` for the count alone. After the sample requests on a fresh database, expect one row with ID 1, Pen and quantity 3. An empty table is valid before the first PUT.
5. **Saving can execute the whole SQL buffer.** Review every statement before using `:w` or `Space W`. For this read-only exercise, press `Space W`, enter `inventory_report.sql` and reopen it under **Saved queries**. Use `Space Bf` in the query window to find it in the tree.
