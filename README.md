# Omarchy Now Playing

Keyboard-driven now-playing controls for the Omarchy shell.

[Documentation](https://iop098321qwe.github.io/omarchy-now-playing/)

## Install

```sh
omarchy plugin add https://github.com/iop098321qwe/omarchy-now-playing --enable
```

The widget defaults to the right side of the bar. Its icon follows the
currently playing app and keeps the last playback icon when nothing is
playing. Left-click to open the panel. Right-click to hide or restore the
track and artist text; this preference is saved.

Installed web apps can supply their site icon through their desktop
entry. For a browser that reports an HTTPS page URL, the widget tries
the site's `/favicon.ico`. If there is no usable app icon, the widget
tries the player's artwork before showing the generic playback symbol.
Remote images use Python 3 and curl. No browser extension is required.

For a global shortcut, add this to `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + CTRL + M", "Now Playing", { panel = "grymm.now-playing" })
```

## Controls

- `?`: show or hide shortcut hints.
- `Space`: play or pause.
- `o`: focus the selected media source's app on its workspace, even when
  paused or stopped. Opens its scratchpad if needed. If the app's window
  can't be identified, focus stays where it is.
- `j` / `k`: next or previous track.
- `Shift+J` / `Shift+K`: switch players. Up and Down also switch players.
- `h` / `l`: seek backward or forward 5 seconds.
- `Shift+H` / `Shift+L`: seek backward or forward 15 seconds.
- `-` / `+`: lower or raise player volume.
- `m` or the panel's Mute/Unmute button: toggle system output mute.
- `s` / `r`: toggle shuffle or cycle repeat mode.
- `a`: toggle the selected Spotify track in Liked Songs.
- `Tab` / `Shift+Tab`: switch to the next or previous bar panel.
- `Esc` or any unassigned key received by the panel: close the panel.

Playback controls depend on what the selected MPRIS player supports.
System mute works even when no player is open.

## Spotify queue and Liked Songs

Follow the [Spotify setup guide][spotify-setup] to connect your account.
When Spotify is selected, the track wheel shows the current track between
the previous track and the next queued item, when known. Press `j` to go
forward or `k` to go back. The wheel uses cached Spotify queue entries to
show the next track as playback advances.
Reconnect if you set up Spotify before queue support was added.

Press `a` or click the Spotify button to add or remove the selected
track from Liked Songs. Other playlists are not supported.

[spotify-setup]: https://iop098321qwe.github.io/omarchy-now-playing/spotify-setup/
