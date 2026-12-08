# Bar display and global shortcut

## Customize the bar display

Right-click the widget to switch between the icon-only view and the
track-and-artist view. Now Playing remembers your choice. A vertical bar
shows only the icon; a horizontal bar may shorten or hide the title when
space is limited.

The icon follows the app playing media and retains the last playback icon
when nothing is playing. A browser that reports an HTTPS page URL can
supply a site favicon; installed web apps can supply an icon through their
desktop entry. If there is no usable icon, Now Playing tries the player's
artwork before showing a generic playback symbol.

## Open the panel from anywhere

Add this binding to `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + CTRL + M", "Now Playing", { panel = "grymm.now-playing" })
```

Press `Super+Ctrl+m` to open the panel, then `?` for shortcut hints.
Press `Esc` in the main playback view or click outside the panel to close it.
