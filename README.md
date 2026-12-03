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

For a global shortcut, add this to `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + CTRL + M", "Now Playing", { panel = "grymm.now-playing" })
```

## Controls

- `?`: show or hide shortcut hints.
- `Space`: play or pause.
- `j` / `k`: next or previous track.
- `Shift+J` / `Shift+K`: switch players. Up and Down also switch players.
- `h` / `l`: seek backward or forward 5 seconds.
- `Shift+H` / `Shift+L`: seek backward or forward 15 seconds.
- `-` / `+`: lower or raise player volume.
- `s` / `r`: toggle shuffle or cycle repeat mode.
- `a`: toggle the selected Spotify track in Liked Songs.
- `Tab` / `Shift+Tab`: switch to the next or previous bar panel.
- `Esc` or any unassigned key received by the panel: close the panel.

The available controls depend on what the selected MPRIS player supports.

## Spotify Liked Songs

Follow the [Spotify setup guide][spotify-setup] to connect your account.
Then press `a` or click the Spotify button to add or remove the selected
track from Liked Songs. Other playlists are not supported.

[spotify-setup]: https://iop098321qwe.github.io/omarchy-now-playing/spotify-setup/
