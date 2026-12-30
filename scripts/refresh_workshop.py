"""Synchronize the offline workshop's source viewer and download with the lab."""

import argparse
import base64
import io
import json
import subprocess
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GUIDE = ROOT / "docs/backend-lab-fa.html"


def refresh(data):
    # Package tracked examples and explicit source previews only. Do not walk
    # local project trees containing .env files, virtualenvs or build output.
    tracked = subprocess.check_output(
        ["git", "ls-files", "-z", "--", "examples/"], cwd=ROOT, text=True
    )
    files = set(tracked.rstrip("\0").split("\0"))

    def read(name):
        path = ROOT / name
        if (
            not path.resolve().is_relative_to(ROOT / "examples")
            or path.resolve() != path
            or (path.name.startswith(".env") and path.name != ".env.example")
        ):
            raise ValueError(f"Refusing to package {name}")
        return path.read_bytes()

    def preview(entries, directory):
        for key in entries:
            name = directory + key.removeprefix("../")
            files.add(name)
            entries[key] = read(name).decode()

    for project, entries in data["projects"].items():
        preview(entries, f"examples/{project}/")
    preview(data["shared"], "examples/")

    out = io.BytesIO()
    with zipfile.ZipFile(out, "w") as archive:
        for name in sorted(files):
            info = zipfile.ZipInfo(name)
            info.external_attr = (0o100755 if name.endswith(".sh") else 0o100644) << 16
            archive.writestr(info, read(name), compress_type=zipfile.ZIP_DEFLATED)
    data["zip"] = base64.b64encode(out.getvalue()).decode()
    return len(files)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--check", action="store_true", help="Fail if the guide is stale"
    )
    args = parser.parse_args()
    html = GUIDE.read_text()
    start = html.index(">", html.index('<script id="data"')) + 1
    end = html.index("</script>", start)
    data = json.loads(html[start:end])
    count = refresh(data)
    payload = json.dumps(data, ensure_ascii=False).replace("<", r"\u003c")
    if payload != html[start:end]:
        if args.check:
            raise SystemExit(
                "Workshop is stale. Run python3 scripts/refresh_workshop.py"
            )
        GUIDE.write_text(html[:start] + payload + html[end:])
    print(f"Workshop synchronized with {count} files")


if __name__ == "__main__":
    main()
