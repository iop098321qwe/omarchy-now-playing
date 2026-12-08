# Spotify search, queue, Liked Songs, and playlists

These features require a [Spotify connection](spotify-setup.md) and
Spotify as the selected player.

## Search for tracks

Press `f` or click the search button. Type a song or artist and press
`Enter` to show matches in the track wheel. Use `j` / `k` or
`Down` / `Up` to move through the results. Press `f` again or click the
field to refine the query.

- Press `Space` to mark or unmark a track. Marks survive new queries
  until you close search.
- Press `Enter` to play the marked tracks immediately in selection order.
  If nothing is marked, it plays the highlighted track. Search closes
  after Spotify confirms playback.
- Press `Shift+Enter` or click **Add to queue** to append the marked
  tracks in selection order. If nothing is marked, this queues the
  highlighted track. Search stays open. If only part of a batch succeeds,
  the panel shows how many were added and keeps the remaining marks.
- Press `Esc` to close search and clear the marks without closing the
  panel. This does not undo playback or queue requests already sent.

Playback and queueing from search require Spotify Premium and playback
permission. If you connected before search was added, press `S` to
reconnect and approve playback control. If there's no active device,
choose one from the wheel and press `Enter` to retry. If none are
listed, open Spotify on a device and retry.

## See what's playing next

The track wheel shows the current track in the middle. The previous track
appears above if Now Playing observed it, and the next queued item appears
below when Spotify provides one.

Press `j` for the next track or `k` for the previous track. Spotify may
restart the current track on the first press of `k`; the wheel moves when
the track changes. Now Playing uses cached queue entries to keep the
preview available while fetching more tracks.

## Add or remove a Liked Song

Press `a` or click the heart button to toggle the current track in
**Liked Songs**. **Liked** or **Removed** appears after Spotify confirms
the change. The panel waits 500 ms after opening or changing tracks before
requesting the status, so quick skips don't trigger a check for every
track. The heart button is dimmed while the status is unknown, but
you can still click it or press `a` to toggle the track.

## Add the current track to a playlist

Press `A` (`Shift+a`) to list playlists owned by your connected Spotify
account, including private playlists. Use `Up` / `Down` or `k` / `j` to
select a playlist, then press `Enter` to add the track shown in the
picker. Press `Esc` to cancel. If playback moves on while the picker is
open, it still adds the track you opened it for.

If you connected Spotify before playlist support was added, press `S`
to reconnect and approve playlist access.
