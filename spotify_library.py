"""Authorize Spotify and manage playback, Liked Songs, and playlists."""

import argparse
import base64
import fcntl
import hashlib
from http.server import BaseHTTPRequestHandler, HTTPServer
import json
import os
from pathlib import Path
import re
import secrets
import subprocess
import tempfile
import time
from urllib.error import HTTPError, URLError
from urllib.parse import parse_qs, urlencode, urlsplit
from urllib.request import Request, urlopen


REDIRECT = "http://127.0.0.1:8765/callback"
ACCOUNTS = "https://accounts.spotify.com"
API = "https://api.spotify.com/v1"
QUEUE_SCOPE = "user-read-playback-state"
QUEUE_LIMIT = 20
PLAYLIST_SCOPES = (
    "user-read-private playlist-read-private "
    "playlist-modify-private playlist-modify-public"
)
PLAYLIST_PAGE_SIZE = 50
PLAYLIST_PAGE_LIMIT = 40
SETUP_DOCS = "https://iop098321qwe.github.io/omarchy-now-playing/spotify-setup/"
DASHBOARD = "https://developer.spotify.com/dashboard"
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
TOKEN = CONFIG / "omarchy" / "now-playing-spotify" / "authorization.json"


class AuthorizationRequired(Exception):
    """The saved Spotify grant needs to be renewed."""


def token_request(**parameters):
    request = Request(f"{ACCOUNTS}/api/token", data=urlencode(parameters).encode())
    with urlopen(request, timeout=10) as response:
        return json.loads(response.read(65536))


def store_authorization(client_id, refresh_token, scope):
    with tempfile.NamedTemporaryFile(dir=TOKEN.parent, mode="w", delete=False) as file:
        temporary = Path(file.name)
        try:
            json.dump({
                "client_id": client_id, "refresh_token": refresh_token,
                "scope": scope,
            }, file)
            file.close()
            temporary.replace(TOKEN)
        finally:
            temporary.unlink(missing_ok=True)


def open_browser(*urls):
    subprocess.run(["omarchy", "launch", "browser", *urls], check=True, timeout=15)


def authorize(client_id):
    verifier = secrets.token_urlsafe(64)
    challenge = base64.urlsafe_b64encode(hashlib.sha256(verifier.encode()).digest())
    state = secrets.token_urlsafe(32)
    result = {}

    class Callback(BaseHTTPRequestHandler):
        def log_message(self, *_args):
            pass

        def do_GET(self):
            path = urlsplit(self.path)
            fields = parse_qs(path.query)
            if path.path != "/callback" or fields.get("state") != [state]:
                self.send_error(400)
                return
            result.update(fields)
            self.send_response(200)
            self.send_header("Content-Type", "text/plain; charset=utf-8")
            self.end_headers()
            self.wfile.write(b"Return to Now Playing to check authorization.")

    query = urlencode({
        "client_id": client_id,
        "response_type": "code",
        "redirect_uri": REDIRECT,
        "scope": (
            f"user-library-read user-library-modify {QUEUE_SCOPE} {PLAYLIST_SCOPES}"
        ),
        "state": state,
        "code_challenge_method": "S256",
        "code_challenge": challenge.rstrip(b"=").decode(),
    })
    with HTTPServer(("127.0.0.1", 8765), Callback) as server:
        server.timeout = 1
        url = f"{ACCOUNTS}/authorize?{query}"
        print(f"Authorize in your browser:\n{url}", flush=True)
        open_browser(url)
        deadline = time.monotonic() + 180
        while not result and time.monotonic() < deadline:
            server.handle_request()

    if "code" not in result:
        raise ValueError("Spotify authorization was denied or timed out.")
    tokens = token_request(
        grant_type="authorization_code", code=result["code"][0],
        redirect_uri=REDIRECT, client_id=client_id, code_verifier=verifier,
    )
    store_authorization(client_id, tokens["refresh_token"], tokens.get("scope", ""))
    print("Spotify authorization saved.")


def access_token(required_scopes=""):
    credentials = json.loads(TOKEN.read_text())
    client_id = credentials["client_id"]
    refresh = credentials["refresh_token"]
    try:
        tokens = token_request(
            grant_type="refresh_token", refresh_token=refresh, client_id=client_id,
        )
    except HTTPError as error:
        if error.code == 400 and json.loads(error.read(4096)).get("error") == "invalid_grant":
            raise AuthorizationRequired from error
        raise
    scope = tokens.get("scope", credentials.get("scope", ""))
    next_refresh = tokens.get("refresh_token", refresh)
    if next_refresh != refresh or scope != credentials.get("scope", ""):
        store_authorization(client_id, next_refresh, scope)
    if not set(required_scopes.split()).issubset(scope.split()):
        raise AuthorizationRequired
    return tokens["access_token"]


def queue_status():
    request = Request(
        f"{API}/me/player/queue",
        headers={"Authorization": f"Bearer {access_token()}"},
    )
    with urlopen(request, timeout=10) as response:
        data = json.loads(response.read(1024 * 1024))
    entries = []
    for item in data["queue"][:QUEUE_LIMIT]:
        artists = ", ".join(artist["name"] for artist in item.get("artists", []))
        entries.append({
            "uri": item.get("uri", ""),
            "title": item.get("name", "")[:256],
            "artist": (artists or item.get("show", {}).get("name", ""))[:256],
        })
    return {
        "current": (data["currently_playing"] or {}).get("uri", ""),
        "entries": entries,
    }


def library_status(track, toggle):
    query = urlencode({"uris": f"spotify:track:{track}"})
    library = f"{API}/me/library"
    headers = {"Authorization": f"Bearer {access_token()}"}
    request = Request(f"{library}/contains?{query}", headers=headers)
    with urlopen(request, timeout=10) as response:
        result = json.loads(response.read(256))
    if not isinstance(result, list) or len(result) != 1 or type(result[0]) is not bool:
        raise ValueError("Invalid Spotify library status.")
    liked = result[0]
    if not toggle:
        return liked

    request = Request(
        f"{library}?{query}", data=b"", method="DELETE" if liked else "PUT",
        headers=headers,
    )
    with urlopen(request, timeout=10) as response:
        if response.status != 200:
            raise ValueError("Spotify did not confirm the library change.")
    return not liked


def spotify_json(path, headers, body=None):
    request = Request(f"{API}/{path}", headers=headers, data=body)
    with urlopen(request, timeout=10) as response:
        return json.loads(response.read(1024 * 1024))


def owned_playlists(headers):
    account = spotify_json("me", headers)["id"]
    playlists = {}
    for page in range(PLAYLIST_PAGE_LIMIT):
        query = urlencode({
            "limit": PLAYLIST_PAGE_SIZE, "offset": page * PLAYLIST_PAGE_SIZE,
        })
        data = spotify_json(f"me/playlists?{query}", headers)
        for entry in data["items"][:PLAYLIST_PAGE_SIZE]:
            if not entry or entry["owner"]["id"] != account:
                continue
            playlist = entry["id"]
            if re.fullmatch(r"[A-Za-z0-9]{22}", playlist):
                playlists[playlist] = {"id": playlist, "name": entry["name"][:256]}
        if not data["next"]:
            break
    return list(playlists.values())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=(
        "authorize", "setup", "client-id", "status", "toggle", "queue",
        "playlists", "playlist-add",
    ))
    parser.add_argument("id", nargs="?")
    parser.add_argument("playlist", nargs="?")
    args = parser.parse_args()
    if args.action in ("setup", "client-id", "queue", "playlists"):
        if args.id is not None:
            parser.error(f"{args.action} does not take a Spotify ID.")
    elif not args.id:
        parser.error("A Spotify ID is required.")
    length = 32 if args.action == "authorize" else 22
    if args.id and not re.fullmatch(rf"[A-Za-z0-9]{{{length}}}", args.id):
        parser.error("Invalid Spotify ID.")
    playlist_action = args.action in ("playlists", "playlist-add")
    if args.action == "playlist-add":
        if not re.fullmatch(r"[A-Za-z0-9]{22}", args.playlist or ""):
            parser.error("A valid Spotify playlist ID is required.")
    elif args.playlist is not None:
        parser.error(f"{args.action} does not take a playlist ID.")
    needs_token = playlist_action or args.action in ("status", "toggle", "queue")
    if needs_token and not TOKEN.is_file():
        return 3

    try:
        if args.action == "setup":
            open_browser(SETUP_DOCS, DASHBOARD)
            return 0
        if args.action == "client-id":
            if TOKEN.is_file():
                client_id = json.loads(TOKEN.read_text()).get("client_id", "")
                if isinstance(client_id, str) and re.fullmatch(r"[A-Za-z0-9]{32}", client_id):
                    print(client_id)
            return 0
        TOKEN.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
        with (TOKEN.parent / "lock").open("a") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            if args.action == "authorize":
                authorize(args.id)
            elif args.action == "queue":
                print(json.dumps(queue_status()))
            elif playlist_action:
                headers = {"Authorization": f"Bearer {access_token(PLAYLIST_SCOPES)}"}
                if args.action == "playlists":
                    print(json.dumps(owned_playlists(headers)))
                else:
                    headers["Content-Type"] = "application/json"
                    body = json.dumps({"uris": [f"spotify:track:{args.id}"]}).encode()
                    spotify_json(f"playlists/{args.playlist}/items", headers, body)
            else:
                return 0 if library_status(args.id, args.action == "toggle") else 4
    except AuthorizationRequired:
        return 3
    except HTTPError as error:
        if args.action == "queue" and error.code == 429:
            retry_after = error.headers.get("Retry-After", "")
            print(retry_after if retry_after.isdecimal() else "30")
            return 5
        print(f"Spotify request failed (HTTP {error.code}).")
        if needs_token and error.code == 401:
            return 3
        if needs_token and error.code == 403 and not playlist_action:
            return 3
        return 1
    except (OSError, URLError, ValueError, KeyError, TypeError,
            AttributeError, subprocess.SubprocessError) as error:
        print(f"Spotify operation failed ({type(error).__name__}).")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
