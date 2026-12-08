# Troubleshoot Spotify setup, search, and playback

## Search is unavailable

Open the Spotify desktop app and
[select it in Now Playing](media-sources.md). If the search button is
still missing, start a track and check that Spotify is
[connected](spotify-setup.md).

## Spotify asks you to reconnect

Follow the [reconnection steps](spotify-setup.md#reconnect-spotify).
The queue preview needs permission to read playback state; playing or
queueing search results needs permission to control playback and a
Spotify Premium account. Liked Songs and playlists have their own
permissions.

## Spotify rejects the redirect URI or denies access

- Verify that the Spotify app registers exactly
  `http://127.0.0.1:8765/callback` and that the client ID belongs to that
  same app.
- If the app is in development mode, make sure the account you're
  authorizing is allowed to use it. Sign in with the account you use for
  playback.

## Spotify cannot find a playback device

If the device picker opens, highlight an available device with `j` or `k`
and press `Enter` to retry. If no device is offered, open Spotify on the
device you want to use, start playback there, and try again. Press `Esc`
to cancel search and return to the main Now Playing view.

## Only some tracks were added to the queue

Now Playing sends one request per track. If a batch stops partway through,
the count shows how many additions Spotify confirmed, and the remaining
tracks stay marked. If you choose a device from the picker, Now Playing
retries only the remaining tracks on that device. If Spotify did not
confirm the last request, check the queue in Spotify before retrying.
A track may already be there even though it is still marked.

If Spotify says it is limiting requests, wait before retrying. Check
Spotify's own queue if the panel's preview hasn't caught up.

## Disconnect Spotify

Revoke access from your
[Spotify account's app permissions](https://www.spotify.com/account/apps/).
