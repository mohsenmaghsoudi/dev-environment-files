"""Deliver a profile password to one Dadbod client without changing SQL stdin."""

import os
import shutil
import subprocess
import sys
from urllib.parse import urlsplit


def from_file(path, key):
    # Match the simple project .env syntax. Never source code or expand variables.
    result = None
    try:
        with open(os.path.expanduser(path), "rb") as source:
            for line in source:
                name, sep, value = line.partition(b"=")
                fields = name.split()
                if sep and fields in ([key.encode()], [b"export", key.encode()]):
                    result = value.strip()
                    if (
                        len(result) >= 2
                        and result[:1] in (b'"', b"'")
                        and result[:1] == result[-1:]
                    ):
                        result = result[1:-1]
    except OSError:
        sys.exit("Cannot read the profile's .env file. Check :DBProfiles.")
    return result


def lookup(provider, key, path):
    if provider == "env":
        return os.environb.pop(key.encode(), None)
    if provider == "file":
        return from_file(path, key)
    if provider == "keepass":
        cmd = ["secret-tool", "lookup", "nvim-db", key]
    elif provider == "vault":
        mount, entry = key.split("/", 1)
        cmd = ["vault", "kv", "get", f"-mount={mount}", "-field=password", entry]
    else:
        sys.exit("Unknown database password provider")
    try:
        return subprocess.check_output(
            cmd, stdin=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=30
        )
    except FileNotFoundError:
        sys.exit(f"Install {cmd[0]} for this database profile")
    except (subprocess.CalledProcessError, subprocess.TimeoutExpired):
        sys.exit(f"{provider} lookup failed. Check access, login and the profile.")


def private_file(data):
    fd = os.memfd_create("db-options", flags=0)
    os.fchmod(fd, 0o600)
    with os.fdopen(fd, "wb", closefd=False) as out:
        out.write(data)
    os.lseek(fd, 0, os.SEEK_SET)
    return f"/proc/self/fd/{fd}"


def main():
    provider, key, path, mode, program, *args = sys.argv[1:]
    client = shutil.which(program)
    if not client and program in ("mysql", "mariadb"):
        client = shutil.which("mariadb" if program == "mysql" else "mysql")
    if not client:
        sys.exit(f"Install the {program} client for this database profile")

    password = lookup(provider, key, path)
    if not password or b"\0" in password:
        sys.exit(
            f"Missing or invalid database password from {provider}. Check :DBProfiles."
        )

    if mode == "defaults":
        escaped = password.replace(b"\\", b"\\\\").replace(b'"', b'\\"')
        escaped = escaped.replace(b"\n", b"\\n").replace(b"\r", b"\\r")
        file = private_file(b'[client]\npassword="' + escaped + b'"\n')
        args[:0] = ["--defaults-file=" + file, "--protocol=TCP"]
        if (
            os.path.basename(os.path.realpath(client)) == "mariadb"
            and "--binary-as-hex" in args
        ):
            args.remove("--binary-as-hex")
        os.environ.pop("MYSQL_PWD", None)
    elif mode == "pgpass":
        if b"\n" in password or b"\r" in password:
            sys.exit("PostgreSQL profiles require a single-line password")
        url = urlsplit(args[args.index("--dbname") + 1])
        # Match the literal host spelling that libpq sees in the URI.
        host = url.netloc.split("@")[1].split(":")[0]
        fields = [host, str(url.port or 5432), url.path[1:], url.username]
        escaped = password.replace(b"\\", b"\\\\").replace(b":", b"\\:")
        # Do not let inherited libpq defaults redirect the registered target.
        for variable in ("PGPASSWORD", "PGHOSTADDR", "PGSERVICE", "PGPORT"):
            os.environ.pop(variable, None)
        os.environ["PGPASSFILE"] = private_file(
            ":".join(fields).encode() + b":" + escaped + b"\n"
        )
    else:
        os.environb[mode.encode()] = password
    os.execv(client, [client, *args])


if __name__ == "__main__":
    main()
