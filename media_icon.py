"""Fetch a small HTTPS raster image for the Now Playing bar."""

import base64
import subprocess
import sys
from urllib.parse import urlsplit


MAX_BYTES = 256 * 1024


def main(url):
    parsed = urlsplit(url)
    if parsed.scheme != "https" or not parsed.hostname or parsed.username is not None:
        return

    result = subprocess.run(
        [
            "curl", "-q", "--fail", "--silent", "--globoff", "--proto", "=https",
            "--max-time", "4", "--max-filesize", str(MAX_BYTES), "--", url,
        ],
        capture_output=True,
        timeout=5,
        check=True,
    )
    data = result.stdout
    if len(data) > MAX_BYTES:
        return
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        kind = "png"
    elif data.startswith(b"\x00\x00\x01\x00"):
        kind = "x-icon"
    elif data.startswith(b"\xff\xd8\xff"):
        kind = "jpeg"
    elif data.startswith(b"RIFF") and data[8:12] == b"WEBP":
        kind = "webp"
    else:
        return
    print(f"data:image/{kind};base64,{base64.b64encode(data).decode('ascii')}")


if __name__ == "__main__":
    try:
        main(sys.argv[1])
    except (OSError, ValueError, subprocess.SubprocessError):
        pass
