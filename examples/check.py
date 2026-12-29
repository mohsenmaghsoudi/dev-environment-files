"""Run from examples after preparing the four projects and starting Compose."""

import json
import os
import socket
import subprocess as sp
import tempfile
import time
from http.client import HTTPConnection
from pathlib import Path

ROOT = Path(__file__).resolve().parent


def check(project, port, command):
    path = ROOT / project
    with socket.socket() as sock:
        sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        sock.bind(("127.0.0.1", port))  # Abort before sending writes to a busy port.
    print(f"Starting {project} on {port}", flush=True)
    with tempfile.TemporaryFile() as log:
        env = dict(os.environ, SHOP_LABEL="terminal")
        proc = sp.Popen(command, cwd=path, stdout=log, stderr=sp.STDOUT, env=env)
        try:
            for _ in range(150):
                if proc.poll() is not None:
                    log.seek(0)
                    raise RuntimeError(log.read().decode())
                conn = HTTPConnection("127.0.0.1", port, timeout=2)
                try:
                    conn.request("GET", "/health")
                    response = conn.getresponse()
                    if response.status == 200:
                        health = json.load(response)
                        if (
                            health.get("label") != env["SHOP_LABEL"]
                            or health.get("database") != "shop_" + project
                        ):
                            raise RuntimeError(
                                f"Unexpected /health response for {project}"
                            )
                        break
                except ConnectionRefusedError:
                    pass
                finally:
                    conn.close()
                time.sleep(0.1)
            else:
                log.seek(0)
                raise RuntimeError(log.read().decode())
            args = ["nvim", "--headless", "-i", "NONE", "-n"]
            if init := os.getenv("LAB_NVIM_INIT"):
                args.extend(["-u", init])
            sp.run(
                [
                    *args,
                    "requests.http",
                    "+luafile ../kulala.lua",
                    '+lua if not vim.g.lab_passed then vim.cmd("cquit 1") end',
                    "+qa!",
                ],
                cwd=path,
                check=True,
                timeout=60,
            )
            rows = sp.check_output(
                [
                    "docker",
                    "compose",
                    "exec",
                    "-T",
                    "postgres",
                    "psql",
                    "-U",
                    "shop",
                    "-d",
                    "shop_" + project,
                    "-Atc",
                    "SELECT * FROM inventory WHERE id IN (1,2) ORDER BY id",
                ],
                cwd=ROOT,
                text=True,
            )
            if rows.strip() != "1|Pen|3":
                raise RuntimeError(rows)
            print(f"\nshop_{project} verified in PostgreSQL")
        finally:
            if proc.poll() is None:
                proc.terminate()
                try:
                    proc.wait(5)
                except sp.TimeoutExpired:
                    proc.kill()
                    proc.wait()


if __name__ == "__main__":
    python = ".venv/bin/python"
    check("fastapi", 8000, [python, "-m", "uvicorn", "app.main:app"])
    check("flask", 5000, [python, "-m", "flask", "--app", "app", "run", "--no-reload"])
    with tempfile.TemporaryDirectory() as tmp:
        binary = Path(tmp) / "shop"
        sp.run(["go", "build", "-o", binary, "."], cwd=ROOT / "go", check=True)
        check("go", 8091, [binary])
    sp.run(["dotnet", "build", "Shop.slnx", "-v", "q"], cwd=ROOT / "dotnet", check=True)
    check("dotnet", 5180, ["dotnet", "Shop/bin/Debug/net10.0/Shop.dll"])
