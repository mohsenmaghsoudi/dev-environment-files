"""Print Dadbod profiles for this copy of the lab. Never read or write secrets."""

import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROJECTS = ("fastapi", "flask", "go", "dotnet")


def profiles(source, separate=False):
    result = {}
    for project in PROJECTS:
        directory = ROOT / project
        if project == "dotnet":
            directory /= "Shop"
        entry = {"url": f"postgresql://shop@127.0.0.1:55432/shop_{project}"}
        key = f"nvim-shop-{project}" if separate else "nvim-shop"
        if source in ("env", "file"):
            entry["env"] = "SHOP_DB_PASSWORD"
            if source == "file":
                entry["file"] = str(directory / ".env")
        elif source == "keepass":
            entry["keepass"] = key
        elif source == "vault":
            entry["vault"] = f"secret/{key}"
        result[f"lab-{project}-{source}"] = entry
    result["lab-sqlite"] = {"url": "sqlite://" + str(ROOT / "db/practice.sqlite")}
    return result


def add_source(parser):
    parser.add_argument(
        "source", choices=("file", "env", "keepass", "vault"), nargs="?", default="file"
    )
    parser.add_argument(
        "--separate",
        action="store_true",
        help="Use a different KeePassXC or Vault key per project",
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    add_source(parser)
    args = parser.parse_args()
    print(
        json.dumps(profiles(args.source, args.separate), indent=2, ensure_ascii=False)
    )
