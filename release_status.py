"""Check GitHub for a newer stable release, with a persistent cooldown."""

import fcntl
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time


INTERVAL = 4 * 60 * 60
RELEASE_API = (
    "https://api.github.com/repos/iop098321qwe/omarchy-now-playing/releases/latest"
)
VERSION_PART = r"(0|[1-9][0-9]{0,8})"
VERSION = re.compile(r"\.".join([VERSION_PART] * 3))


def stable_version(value):
    if isinstance(value, str):
        match = VERSION.fullmatch(value)
        if match:
            return tuple(map(int, match.groups()))
    return ()


def read_object(path):
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def write_state(path, state):
    with tempfile.NamedTemporaryFile(
        mode="w", dir=path.parent, encoding="utf-8", delete=False
    ) as temporary:
        try:
            json.dump(state, temporary)
            temporary.close()
            os.replace(temporary.name, path)
        finally:
            Path(temporary.name).unlink(missing_ok=True)


def online():
    try:
        return subprocess.check_output(
            ["nmcli", "-t", "networking", "connectivity"],
            stderr=subprocess.DEVNULL, timeout=3,
        ).strip() == b"full"
    except (OSError, subprocess.SubprocessError):
        return False


def latest_release():
    try:
        response = subprocess.check_output(
            ["curl", "--disable", "--fail", "--silent", "--max-time", "10",
             "--max-filesize", "262144", RELEASE_API],
            timeout=12,
        )
        release = json.loads(response)
    except (OSError, ValueError, subprocess.SubprocessError):
        return ""
    if (isinstance(release, dict) and release.get("draft") is False
            and release.get("prerelease") is False):
        tag = release.get("tag_name")
        if isinstance(tag, str) and stable_version(tag.removeprefix("v")):
            return tag.removeprefix("v")
    return ""


def release_status(state_dir):
    state_dir.mkdir(mode=0o700, parents=True, exist_ok=True)
    path = state_dir / "release-status.json"
    with (state_dir / "release-status.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        state = read_object(path)
        now = int(time.time())
        attempted = state.get("attempted")
        if type(attempted) is int and 0 <= now - attempted < INTERVAL:
            return state.get("latest"), INTERVAL - (now - attempted)
        if not online():
            return state.get("latest"), INTERVAL

        # Record the attempt before making the request, even if it fails.
        state["attempted"] = int(time.time())
        write_state(path, state)
        latest = latest_release()
        if latest:
            state["latest"] = latest
            write_state(path, state)
        return state.get("latest"), INTERVAL


def main():
    installed = read_object(Path(__file__).with_name("manifest.json")).get("version")
    version = stable_version(installed)
    print(json.dumps({"installed": installed if version else ""}), flush=True)
    if not version or "--check" not in sys.argv[1:]:
        return

    latest, delay = "", INTERVAL
    state_home = os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state"
    try:
        latest, delay = release_status(Path(state_home) / "omarchy-now-playing")
    except OSError:
        pass
    print(json.dumps({
        "update": latest if stable_version(latest) > version else "",
        "delay": delay,
    }))


if __name__ == "__main__":
    main()
