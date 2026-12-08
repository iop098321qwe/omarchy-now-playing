"""Authorize Spotify and manage track search, playback, and the library."""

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
PLAYBACK_SCOPE = "user-modify-playback-state"
QUEUE_LIMIT = 20
SEARCH_LIMIT = 10
SEARCH_QUERY_LIMIT = 256
TRACK_ID = re.compile(r"[A-Za-z0-9]{22}")
DEVICE_ID = re.compile(r"[A-Za-z0-9_-]{1,128}")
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
            f"user-library-read user-library-modify {QUEUE_SCOPE} "
            f"{PLAYBACK_SCOPE} {PLAYLIST_SCOPES}"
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


def search_tracks(query, headers):
    parameters = urlencode({
        "q": query, "type": "track", "limit": SEARCH_LIMIT,
    })
    items = spotify_json(f"search?{parameters}", headers)["tracks"]["items"]
    tracks = {}
    for item in items[:SEARCH_LIMIT]:
        if not item or item.get("is_playable") is False:
            continue
        track = item.get("id", "")
        if not TRACK_ID.fullmatch(track or ""):
            continue
        artists = [artist["name"][:120] for artist in item["artists"][:8]]
        tracks[track] = {
            "id": track, "title": item["name"][:256],
            "artist": ", ".join(artists)[:256],
        }
    return {"items": list(tracks.values())}


def playback_devices(headers):
    items = spotify_json("me/player/devices", headers)["devices"]
    return [
        {"id": device["id"], "title": device["name"][:160],
         "artist": device["type"][:80]}
        for device in items[:20]
        if not device["is_restricted"] and DEVICE_ID.fullmatch(device["id"] or "")
    ]


def playback_arguments(parser, action, value):
    try:
        payload = json.loads(value or "")
        if action == "search":
            if isinstance(payload, str) and 0 < len(payload.strip()) <= SEARCH_QUERY_LIMIT:
                return payload.strip()
        else:
            tracks = payload["tracks"]
            device = payload.get("device", "")
            if (isinstance(tracks, list) and 0 < len(tracks) <= QUEUE_LIMIT
                    and all(TRACK_ID.fullmatch(track) for track in tracks)
                    and len(set(tracks)) == len(tracks)
                    and (device == "" or DEVICE_ID.fullmatch(device))):
                return tracks, device
    except (ValueError, TypeError, KeyError, AttributeError):
        pass
    parser.error(f"Invalid Spotify {action} request.")


def change_playback(action, arguments, headers):
    tracks, device = arguments
    target = {"device_id": device} if device else {}
    completed = []
    if action == "play":
        body = json.dumps({"uris": [f"spotify:track:{track}" for track in tracks]})
        headers["Content-Type"] = "application/json"
        query = f"?{urlencode(target)}" if target else ""
        requests = [
            Request(f"{API}/me/player/play{query}",
                    data=body.encode(), headers=headers, method="PUT"),
        ]
    else:
        requests = []
        for track in tracks:
            query = urlencode(dict(target, uri=f"spotify:track:{track}"))
            requests.append(Request(f"{API}/me/player/queue?{query}", data=b"",
                                    headers=headers, method="POST"))
    for track, request in zip(tracks, requests):
        try:
            with urlopen(request, timeout=10) as response:
                if not 200 <= response.status < 300:
                    return {"error": "failed", "completed": completed}
            completed.append(track)
        except HTTPError as error:
            if error.code == 404:
                try:
                    devices = playback_devices(headers)
                except (OSError, ValueError, KeyError, TypeError):
                    devices = []
                return {"error": "device", "devices": devices, "completed": completed}
            reason = {401: "reconnect", 429: "rateLimit"}.get(error.code, "failed")
            return {"error": reason, "completed": completed}
        except OSError:
            return {"error": "uncertain", "completed": completed}
    return {"completed": tracks}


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
        "playlists", "playlist-add", "search", "play", "queue-add",
    ))
    parser.add_argument("id", nargs="?")
    parser.add_argument("playlist", nargs="?")
    args = parser.parse_args()
    search_action = args.action in ("search", "play", "queue-add")
    if search_action:
        arguments = playback_arguments(parser, args.action, args.id)
    elif args.action in ("setup", "client-id", "queue", "playlists"):
        if args.id is not None:
            parser.error(f"{args.action} does not take a Spotify ID.")
    elif not args.id:
        parser.error("A Spotify ID is required.")
    length = 32 if args.action == "authorize" else 22
    if (not search_action and args.id
            and not re.fullmatch(rf"[A-Za-z0-9]{{{length}}}", args.id)):
        parser.error("Invalid Spotify ID.")
    playlist_action = args.action in ("playlists", "playlist-add")
    if args.action == "playlist-add":
        if not re.fullmatch(r"[A-Za-z0-9]{22}", args.playlist or ""):
            parser.error("A valid Spotify playlist ID is required.")
    elif args.playlist is not None:
        parser.error(f"{args.action} does not take a playlist ID.")
    needs_token = (search_action or playlist_action
                   or args.action in ("status", "toggle", "queue"))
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
            elif search_action:
                scope = (
                    "" if args.action == "search" else f"{QUEUE_SCOPE} {PLAYBACK_SCOPE}"
                )
                headers = {"Authorization": f"Bearer {access_token(scope)}"}
                if args.action == "search":
                    result = search_tracks(arguments, headers)
                else:
                    result = change_playback(args.action, arguments, headers)
                print(json.dumps(result))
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
        if search_action and error.code == 429:
            print(json.dumps({"error": "rateLimit"}))
            return 0
        if args.action == "queue" and error.code == 429:
            retry_after = error.headers.get("Retry-After", "")
            print(retry_after if retry_after.isdecimal() else "30")
            return 5
        print(f"Spotify request failed (HTTP {error.code}).")
        if needs_token and error.code == 401:
            return 3
        if needs_token and error.code == 403 and not playlist_action and not search_action:
            return 3
        return 1
    except (OSError, URLError, ValueError, KeyError, TypeError,
            AttributeError, subprocess.SubprocessError) as error:
        print(f"Spotify operation failed ({type(error).__name__}).")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
