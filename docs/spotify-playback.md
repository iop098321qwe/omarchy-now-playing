# Spotify queue and Liked Songs

These features require a [Spotify connection](spotify-setup.md) and
Spotify as the selected player.

## See what's playing next

The track wheel shows the current track in the middle. The previous track
appears above if Now Playing observed it, and the next queued item appears
below when Spotify provides one.

Press `j` for the next track or `k` for the previous track. Spotify may
restart the current track on the first press of `k`; the wheel moves when
the track changes. Now Playing uses cached queue entries to keep the
preview available while fetching more tracks.

## Add or remove a Liked Song

Press `a` or click the Spotify button to toggle the current track in
**Liked Songs**. **Liked** or **Removed** appears after Spotify confirms
the change. The panel waits 500 ms after opening or changing tracks before
requesting the status, so quick skips don't trigger a check for every
track. The **Like** button is dimmed while the status is unknown, but
you can still click it or press `a` to toggle the track.

Now Playing does not edit other playlists.
