# Troubleshoot players, controls, and icons

## No track appears

Start playback and confirm that the app or browser exposes an MPRIS player.
If the panel shows a different app, try
[switching media sources](media-sources.md).

## A control is unavailable

Playback commands depend on the selected player's capabilities. For
example, a live stream may play and pause without supporting seeking.
If the external-link button marked **o** is disabled, Now Playing could not
identify a unique window for the player. You can still use the playback
commands that the player exposes.

## The bar shows a generic icon

The icon is independent of playback support. Downloading a website favicon
or remote artwork requires Python 3 and curl, with no browser extension.
If the app does not provide a usable icon or artwork, the generic symbol is
expected.

If only Spotify's queue or Liked Songs is affected, see
[Spotify connection troubleshooting](spotify-troubleshooting.md).
