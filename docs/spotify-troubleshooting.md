# Troubleshoot the Spotify connection

## Spotify asks you to reconnect

Select Spotify and press `S` (uppercase) to reopen setup. Use the prefilled
client ID or replace it, then select **Connect**. The prior connection
is replaced only after Spotify approves the new one.

Reconnect if your original authorization predates queue support. The
queue requires permission to read playback state.

## Spotify rejects the redirect URI or denies access

- Verify that the Spotify app registers exactly
  `http://127.0.0.1:8765/callback` and that the client ID belongs to that
  same app.
- If the app is in development mode, make sure the account you're
  authorizing is allowed to use it. Sign in with the account you use for
  playback.

## Disconnect Spotify

Revoke access from your
[Spotify account's app permissions](https://www.spotify.com/account/apps/).
