"""Print Dadbod profiles for this copy of the lab. Never read or write secrets."""

import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROJECTS = ("fastapi", "flask", "go", "dotnet")


def profiles(source):
    result = {}
    for project in PROJECTS:
        directory = ROOT / project
        if project == "dotnet":
            directory /= "Shop"
        entry = {"url": f"postgresql://shop@127.0.0.1:55432/shop_{project}"}
        if source in ("env", "file"):
            entry["env"] = "SHOP_DB_PASSWORD"
            if source == "file":
                entry["file"] = str(directory / ".env")
        elif source == "keepass":
            entry["keepass"] = "nvim-shop"
        elif source == "vault":
            entry["vault"] = "secret/nvim-shop"
        result[f"lab-{project}-{source}"] = entry
    result["lab-sqlite"] = {"url": "sqlite://" + str(ROOT / "db/practice.sqlite")}
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "source", choices=("file", "env", "keepass", "vault"), nargs="?", default="file"
    )
    print(
        json.dumps(profiles(parser.parse_args().source), indent=2, ensure_ascii=False)
    )
