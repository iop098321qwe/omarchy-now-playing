# Spotify search, queue, Liked Songs, and playlists

Select the Spotify desktop app in Now Playing and
[connect your Spotify account](spotify-setup.md) to use these features.

## Search for tracks

1. Press `f` or click the search button. The button expands into a
   search field inside the panel.
2. Type a song title or artist and press `Enter`. The track wheel shows
   up to 10 matches with their artist names.
3. Use `j` / `k` or `Down` / `Up` to move the highlight. Click an
   adjacent result to highlight it. Press `f` again or click the field
   to edit the query.

The wheel's middle entry is highlighted. Press `Space` to mark it or
remove its mark. You can mark up to 20 tracks, and marks carry over when
you search again. `Esc` closes search and clears marks; the Now Playing
panel stays open. Closing search does not undo requests already sent.

## Play now or add to the queue

Playback and queueing require Spotify Premium and permission to control
playback. If search works but Spotify asks you to reconnect when you play
or queue a track, see [Reconnect Spotify](spotify-setup.md#reconnect-spotify).

- **Play now:** Press `Enter` in the wheel or click the highlighted
  track. Spotify starts playing the marked tracks in selection order.
  With no marks, it plays the highlighted track. Search closes on success.
- **Add to queue:** Press `Shift+Enter` in the wheel or click **Add to
  queue**. Now Playing adds the marked tracks to the current queue in
  selection order without interrupting playback. With no marks, it adds
  the highlighted track. Search stays open.

To build a queue from two searches, search for the first song and mark it
with `Space`. Press `f`, search for the second song, then mark that result.
Press `Shift+Enter` from the wheel. Now Playing shows how many tracks were
added and clears only the confirmed marks.

If Spotify needs a device, the wheel shows available devices. Use `j` /
`k` or the arrow keys to choose one, then press `Enter` to retry the play
or queue action on that device. If no device appears or only part of your
batch was added, see [Spotify troubleshooting](spotify-troubleshooting.md).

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
account, including private playlists. Use `j` / `k` or `Down` / `Up` to
select a playlist, then press `Enter` to add the track shown in the
picker. Press `Esc` to cancel. If playback moves on while the picker is
open, it still adds the track you opened it for.

If you connected Spotify before playlist support was added, press `S`
to reconnect and approve playlist access.
