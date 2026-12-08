# Set up Spotify

Connect Spotify to search for tracks, control the queue, manage
**Liked Songs**, and add tracks to your playlists in Now Playing.

## Connect for the first time

1. Open Now Playing while Spotify is selected, then press `S` or click
   **Connect Spotify** at the bottom right. The setup window stays
   open until Spotify connects successfully or you close it.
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
     access to playback state and control, your profile, your library,
     and your playlists.
    Once authorization succeeds, the setup window closes automatically.

Once connected, see [Spotify playback and playlists](spotify-playback.md). If
authorization fails, see [Spotify troubleshooting](spotify-troubleshooting.md).
