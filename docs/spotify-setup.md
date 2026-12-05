# Set up Spotify

Connect Spotify to preview the next track and manage **Liked Songs** in Now
Playing. This integration does not edit other playlists.

## Connect for the first time

1. Open Now Playing while Spotify is selected, then press `a` or click
   **Set up Spotify**. The setup window stays open until Spotify connects
   successfully or you close it.
   Now Playing opens this guide and the
   [Spotify Developer Dashboard](https://developer.spotify.com/dashboard)
   in your regular browser.
2. Create a Spotify app with Web API access. In the app's settings, register
   `http://127.0.0.1:8765/callback` as the redirect URI and save your changes.
   Spotify may require the app owner to have Premium. If the app is in
   development mode, make sure the Spotify account you authorize is
   allowed to use it.
3. Copy the app's **Client ID**, paste it into the setup window, and
   select **Connect** or press Enter. You don't need the client secret.

4. In the browser, sign in to the account you use for playback. Approve
   access to read playback state and read and modify your library. Once
   authorization succeeds, the setup window closes automatically.

## See what's playing next

The track wheel shows the current track in the middle, the previous one
above if Now Playing observed it, and the next queued item below when
Spotify provides it. Press `j` for next or `k` for previous. Spotify may
restart the current track on the first press of `k`; the wheel moves when
the track changes.

While the Spotify panel is open, Now Playing buffers up to 20 upcoming
items for the wheel and refills when 10 or fewer remain. The wheel keeps
using cached items while the refill runs. A shorter Spotify queue may
provide fewer items.

If you connected Spotify before queue support was added, press `Shift+S`
or click **Set up Spotify** and connect again to grant playback access.

## Use Liked Songs

Now Playing checks the track's library status after it stays selected for
about two seconds. Press `a` or click the Spotify button to toggle that
status without waiting for the automatic check. **Liked** or **Removed**
appears after Spotify confirms the change.

## Reconnect or troubleshoot

- **Spotify asks you to reconnect:** Press `a` or click **Set up Spotify**
  again. Use the prefilled client ID or replace it, then select **Connect**.
  This also applies if your authorization expires or you previously granted
  only the permission to modify your library.
- **You want to change the client ID:** Press `Shift+S` or click **Set up
  Spotify** while Spotify is selected, even if the current connection works.
  The old connection is replaced only after Spotify approves the new one.
- **Spotify rejects the redirect URI:** Confirm the registered value is
  exactly `http://127.0.0.1:8765/callback` and that you used the client ID
  for that app.
- **Spotify denies access:** Check the app's development-mode user list and
  confirm that you signed in to the Spotify account you intended to use.

To disconnect, remove the app from your
[Spotify account's app permissions](https://www.spotify.com/account/apps/).
