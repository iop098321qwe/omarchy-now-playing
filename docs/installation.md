# Installation and first use

You need Omarchy and an app or browser that exposes an MPRIS media player.

1. Install and enable the plugin:

   ```sh
   omarchy plugin add https://github.com/iop098321qwe/omarchy-now-playing --enable
   ```

2. Start playback. Look for Now Playing on the right side of the bar by
   default.
3. Left-click the widget to open the panel. Press `?` to show shortcut hints
   and `Space` to pause or resume.

For catalog search and queue management, open the Spotify desktop app and
[connect Spotify](spotify-setup.md). You can use the basic playback
controls before connecting.

## Check for updates

The panel footer shows the installed version. An update icon appears beside it
when a newer stable release is available. The widget checks GitHub only while
online and at most once every four hours. To disable update checks, run:

```sh
omarchy bar set grymm.now-playing checkForUpdates false --json
```

## Next steps

For keyboard access without clicking the bar, set up a
[global shortcut](bar-and-shortcut.md#open-the-panel-from-anywhere).
If the panel does not show your track, see
[player troubleshooting](troubleshooting.md).
