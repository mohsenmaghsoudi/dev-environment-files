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
