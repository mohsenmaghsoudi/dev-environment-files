"""Start one local inventory API using the same source as its Dadbod example."""

import argparse
import os
import subprocess
from pathlib import Path

from profiles import PROJECTS, ROOT, add_source, profiles

COMMANDS = {
    "fastapi": [".venv/bin/python", "-m", "uvicorn", "app.main:app"],
    "flask": [".venv/bin/python", "-m", "flask", "--app", "app", "run", "--no-reload"],
    "go": ["go", "run", "."],
    "dotnet": ["dotnet", "run", "--project", "Shop", "--launch-profile", "Inventory"],
}


def file_password(path, key):
    # Read just one literal value. Never execute the contents of a .env file.
    password = ""
    for line in Path(path).read_text().splitlines():
        name, sep, value = line.partition("=")
        if sep and name.split() in ([key], ["export", key]):
            password = value.strip()
            if (
                len(password) >= 2
                and password[0] in ("'", '"')
                and password[0] == password[-1]
            ):
                password = password[1:-1]
    return password


def lookup(entry):
    if "file" in entry:
        return file_password(entry["file"], entry["env"])
    if "env" in entry:
        return os.environ.get(entry["env"], "")
    if "keepass" in entry:
        command = ["secret-tool", "lookup", "nvim-db", entry["keepass"]]
    else:
        mount, path = entry["vault"].split("/", 1)
        command = ["vault", "kv", "get", f"-mount={mount}", "-field=password", path]
    return subprocess.check_output(
        command, stdin=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=30
    ).decode()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project", choices=PROJECTS)
    add_source(parser)
    args = parser.parse_args()
    name = f"lab-{args.project}-{args.source}"
    entry = profiles(args.source, args.separate)[name]
    try:
        password = lookup(entry)
    except (OSError, UnicodeError, subprocess.SubprocessError):
        parser.error(f"{name} lookup failed. Check the file, CLI, login and key.")
    if not password or any(char in password for char in "\0\r\n"):
        parser.error(f"{name} requires a nonempty single-line database password.")

    env = os.environ.copy()
    env.pop("VAULT_TOKEN", None)
    env["SHOP_DB_PASSWORD"] = password
    command = COMMANDS[args.project]
    os.chdir(ROOT / args.project)
    print(f"Starting {name}. Check /health to verify PostgreSQL.", flush=True)
    try:
        os.execvpe(command[0], command, env)
    except OSError:
        parser.error(
            f"Cannot start {command[0]}. Run bash prepare.sh from examples first."
        )


if __name__ == "__main__":
    main()
