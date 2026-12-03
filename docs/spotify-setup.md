# Set up Spotify

Connect Spotify to add and remove tracks from **Liked Songs** in Now Playing.
This integration does not edit other playlists.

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

4. In the browser, sign in to the account whose Liked Songs you want to
   manage. Approve the request to read and modify your library. Once
   authorization succeeds, the setup window closes automatically.

## Use Liked Songs

Now Playing checks the track's library status when you open the panel or
when the selected track changes while the panel is open. Press `a` or click
the Spotify button to toggle that status. **Liked** or **Removed** appears
after Spotify confirms the change.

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
