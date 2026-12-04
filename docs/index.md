# Get started with Now Playing

Now Playing puts track details and playback controls in the Omarchy bar.
It works with desktop apps and browsers that expose an MPRIS media player.

## Install and open the panel

1. Install and enable the widget:

   The installation command is shown on one line for easy copying.

   ```sh
   omarchy plugin add https://github.com/iop098321qwe/omarchy-now-playing --enable
   ```

2. Start playback in a supported app, then look for the track on the right
   side of the bar.
3. Left-click the widget to open the panel. Press `?` to see the shortcuts
   without leaving the panel.

Right-click the widget to switch between the icon-only view and the
track-and-artist view. Now Playing remembers your choice.

## Open the panel from anywhere

Add this binding to `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + CTRL + M", "Now Playing", { panel = "grymm.now-playing" })
```

With the panel open, you can switch media sources or jump back to the
selected app. See [Playback controls](controls.md) for the shortcuts and
what happens when the player is paused.

## If the bar has no track or app icon

- If there is no track, start playback and check that your app exposes an
  MPRIS player. The available actions depend on what that player supports.
- If the track appears with a generic icon, playback controls can still
  work. Downloading remote artwork and website icons requires Python 3 and
  curl; it does not require a browser extension.

To manage your Spotify library from the panel, follow
[Set up Spotify](spotify-setup.md).
