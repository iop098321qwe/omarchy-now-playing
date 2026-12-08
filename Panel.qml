import QtCore
import QtQuick
import QtQuick.Controls as QtControls
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Panel {
  id: root
  moduleName: "grymm.now-playing"

  readonly property var media: bar?.shell?.firstPartyServiceFor("omarchy.media") ?? null
  // Brave can keep its MPRIS service after the last media tab closes.
  readonly property var players: Mpris.players.values.filter(p =>
    !/^org\.mpris\.MediaPlayer2\.brave(?:\.|$)/.test(p.dbusName)
    || p.playbackState !== MprisPlaybackState.Stopped || p.canPlay)
  property string selectedPlayer: ""
  property var playingNames: []
  property var playbackHistory: []
  property bool hintsVisible: false
  property string spotifyNoticeKey: ""
  property string playlistTrack: ""
  property string playlistTrackTitle: ""
  property var playlistEntries: []
  property var playlistRequest: []
  property bool searchOpen: false
  property int searchSession: 0
  property var searchRequest: null
  property var searchResults: []
  property var searchMarks: []
  property int searchIndex: 0
  property var searchDevices: []
  property int searchDeviceIndex: 0
  property var searchDeviceRequest: null
  property string searchFeedback: ""
  property int searchQueued: 0
  readonly property bool canSearchSpotify: spotifySelected && spotifyConnected
  readonly property bool searchBusy: !!searchRequest
    || (spotifySearch.running && spotifySearch.session === searchSession)
  readonly property bool searchPlaybackBusy:
    (searchRequest !== null && searchRequest.action !== "search")
    || (spotifySearch.running && spotifySearch.session === searchSession
      && spotifySearch.request?.action !== "search")
  readonly property var searchHighlight: searchResults[searchIndex] ?? null
  readonly property var searchTracks: searchMarks.length ? searchMarks
    : searchHighlight ? [searchHighlight.id] : []
  property var spotifyLiked: null
  property bool spotifyNeedsSetup: false
  property bool spotifyConnected: false
  property string spotifySetupFeedback: ""
  property bool spotifyStatusPending: false
  property string spotifyTogglePending: ""
  property bool spotifyQueuePending: false
  property var spotifyQueueSnapshot: null
  property var spotifyHistory: []
  property int spotifyStep: 1
  property double spotifyStepAt: 0
  signal spotifyWheelStep(int direction)
  property bool spotifyQueueUnavailable: false
  property double spotifyQueueRetryAt: 0
  property double spotifyQueueRequestedAt: 0
  property string spotifyQueueRetriedFor: ""
  property int spotifyQueueSession: 0
  readonly property int spotifyQueueLimit: 20
  readonly property int spotifyQueueRefillAt: 10
  readonly property string spotifyScript: decodeURIComponent(
    Qt.resolvedUrl("spotify_library.py").toString().replace(/^(?:file|qs):\/\//, ""))
  readonly property var recentPlayers: playbackHistory
    .map(name => players.find(p => p.dbusName === name)).filter(p => !!p)
  readonly property var playingPlayer: recentPlayers.find(p => p.isPlaying)
    ?? players.find(p => p.isPlaying) ?? null
  readonly property var selectedSource: players.find(p => p.dbusName === selectedPlayer)
  readonly property var activeSource: players.find(
    p => p.dbusName === media?.activePlayer?.dbusName)
  readonly property var player: selectedSource ?? playingPlayer
    ?? recentPlayers[0] ?? activeSource ?? players[0] ?? null
  readonly property string playerWindowAddress: opened ? findPlayerWindowAddress(player) : ""
  // Resolve the icon from the same source as the bar text and panel controls,
  // including players that were already paused when the widget started.
  readonly property var iconPlayer: player
  readonly property var webAppEntry: webAppForPlayer(iconPlayer)
  readonly property string sourceIcon: playerIcon(iconPlayer, webAppEntry)
  readonly property string sourceFavicon: webAppEntry ? "" : siteIcon(iconPlayer)
  readonly property string sourceArtwork: artworkIcon(iconPlayer)
  property string lastPlayedIcon: ""
  readonly property string imageScript: decodeURIComponent(
    Qt.resolvedUrl("media_icon.py").toString().replace(/^(?:file|qs):\/\//, ""))
  readonly property bool iconOnly: settings?.iconOnly === true
  readonly property bool updateChecksEnabled: settings?.checkForUpdates !== false
  property string installedVersion: ""
  property string updateVersion: ""
  readonly property color foreground: bar?.foreground ?? Commons.Color.foreground
  readonly property bool playing: !!player?.isPlaying
  readonly property var spotifyPlayer: players.find(
    p => p.dbusName === "org.mpris.MediaPlayer2.spotify")
  readonly property bool spotifySelected: !!spotifyPlayer && player === spotifyPlayer
  readonly property bool spotifyQueueActive: opened && spotifySelected
  readonly property string spotifyItemUri: {
    const url = String(spotifyPlayer?.metadata?.["xesam:url"] ?? "")
    const uri = url.replace(/^https:\/\/open\.spotify\.com\/(track|episode)\//, "spotify:$1:")
    const match = /^(spotify:(?:track|episode):[a-zA-Z0-9]{22})(?:\?.*)?$/.exec(uri)
    return match ? match[1] : ""
  }
  readonly property string spotifyTrack: spotifySelected && spotifyItemUri.startsWith("spotify:track:")
    ? spotifyItemUri.slice(14) : ""
  readonly property var spotifyQueueEntries: spotifyQueueSnapshot
    && spotifyQueueSnapshot.current === spotifyItemUri
    ? spotifyQueueSnapshot.entries : []
  readonly property var spotifyPreviousItem: spotifyHistory[spotifyHistory.length - 2]
  readonly property string title: player?.trackTitle.slice(0, 256) ?? ""
  readonly property string artist: player?.trackArtist.slice(0, 256) ?? ""
  readonly property real barPadding: Style.space(16)
  readonly property real barLabelLimit: {
    const gap = rightBarGap()
    if (gap === null) return Style.space(145)
    const budget = Math.floor(gap * 0.75)
    return Math.max(0,
      budget - barPadding - playbackIcon.width - barRow.spacing)
  }
  readonly property real length: player?.lengthSupported ? Math.max(0, player.length) : 0
  readonly property bool canSeek: !!player?.canSeek
  readonly property int seekStep: 5
  readonly property int seekShiftStep: 30
  readonly property int seekAltStep: 1
  readonly property bool canToggle: !!player && (player.canTogglePlaying
    || (playing ? player.canPause : player.canPlay))
  readonly property var playbackStreams: player
    ? Pipewire.nodes.values.filter(isPlaybackStream) : []
  readonly property var playerStreams: streamsForPlayer(player, playbackStreams)
  readonly property var systemOutput: Pipewire.defaultAudioSink
  readonly property bool canVolume: playerStreams.length > 0
    || (!!player?.volumeSupported && !!player?.canControl)
  readonly property int volumeLimit: playerStreams.length > 0 ? 150 : 100
  // Use the loudest stream as the app's level when its streams differ.
  readonly property int volumePercent: Math.round(100 * (playerStreams.length > 0
    ? Math.max(...playerStreams.map(stream => stream.audio.volume))
    : (player?.volume ?? 0)))
  readonly property bool canShuffle: !!player?.shuffleSupported && !!player?.canControl
  readonly property bool canRepeat: !!player?.loopSupported && !!player?.canControl

  // Quickshell projects Position from its last update. Read it periodically
  // while this panel is visible so progress advances between MPRIS signals.
  readonly property real position: readPosition(clock.tick)
  function readPosition(tick) {
    return player?.positionSupported ? Math.max(0, player.position) : 0
  }

  implicitHeight: bar?.barSize ?? Style.bar.sizeHorizontal
  implicitWidth: bar?.vertical ? implicitHeight : barRow.implicitWidth + barPadding

  function playerIcon(sourcePlayer, webApp) {
    if (!sourcePlayer) return ""

    const desktopId = (sourcePlayer.desktopEntry || "").replace(/\.desktop$/, "")
    const busId = sourcePlayer.dbusName.split(".")[3] ?? ""
    if (busId === "spotify") {
      // Load the packaged icon directly so Omarchy's theme cannot recolor it.
      const data = StandardPaths.GenericDataLocation
      const original = String(StandardPaths.locate(data, "pixmaps/spotify-client.png"))
        || String(StandardPaths.locate(data, "icons/hicolor/48x48/apps/spotify.png"))
      if (original) return original
    }
    const entry = webApp || (desktopId && DesktopEntries.byId(desktopId))
      || DesktopEntries.heuristicLookup(desktopId || busId)
      || ((busId === "brave") && DesktopEntries.byId("brave-origin"))
    if (entry?.icon?.startsWith("/")) {
      return "file://" + entry.icon.split("/").map(encodeURIComponent).join("/")
    }
    const icon = entry?.icon || desktopId || busId
    return /^[\w.-]+$/.test(icon) ? Quickshell.iconPath(icon, true) : ""
  }

  function browserPlayer(sourcePlayer) {
    const busId = sourcePlayer.dbusName.split(".")[3] ?? ""
    const desktopId = (sourcePlayer.desktopEntry || "").replace(/\.desktop$/, "")
    const browser = /^(?:brave(?:-browser|-origin)?|chromium|chrome|google-chrome(?:-stable)?|firefox|librewolf|vivaldi(?:-stable)?|microsoft-edge(?:-stable)?|org\.mozilla\.firefox|com\.brave\.Browser)$/i
    return browser.test(desktopId || busId)
  }

  function webAppForPlayer(sourcePlayer) {
    if (!sourcePlayer || !browserPlayer(sourcePlayer)) return null

    const page = webLocation(sourcePlayer.metadata?.["xesam:url"])
    const installedApp = page && webAppForLocation(page)
    if (installedApp) return installedApp

    // Chromium's MPRIS instance suffix identifies the browser process.
    const instance = /\.instance(\d+)$/.exec(sourcePlayer.dbusName)
    if (!instance) return null
    const title = sourcePlayer.trackTitle.trim().toLowerCase()

    const windows = Hyprland.toplevels.values.filter(window =>
      window.lastIpcObject?.pid === Number(instance[1]))
    const entries = DesktopEntries.applications.values
    let match = null
    for (const window of windows) {
      const appId = window.wayland?.appId || window.lastIpcObject.class
      if (!appId) continue
      const appClass = webAppClass(appId)
      if (!appClass && !/^[\w-]+-[a-p]{32}-/i.test(appId)) continue
      const entriesForWindow = entries.filter(entry => entry.icon && entry.startupClass
        && (entry.startupClass.toLowerCase() === appId.toLowerCase()
          || (appClass && entry.command[0]?.split("/").pop() === "omarchy-launch-webapp"
            && webAppClass(entry.startupClass) === appClass)))
      if (entriesForWindow.length !== 1) continue
      const entry = entriesForWindow[0]

      // Feed-based web apps can report a clip title while their window
      // keeps the feed title. Use the app icon if no other window can
      // own the media session.
      if (!page && windows.length === 1) return entry
      if (!title) continue
      const isXPost = /^(?:www\.)?(?:x|twitter)\.com__/.test(appClass)
      const matchingWindows = windows.filter(candidate =>
        matchesMediaTitle(candidate.wayland?.title || candidate.lastIpcObject.title || "",
          title, entry.name, isXPost))
      if (matchingWindows.length !== 1 || matchingWindows[0] !== window) continue
      if (match) return null
      match = entry
    }
    return match
  }

  function webLocation(value) {
    const text = String(value ?? "")
    if (!/^https?:\/\//i.test(text)) return null
    try {
      const url = new URL(text)
      if (!url.hostname || url.username || url.password) return null
      const defaultPort = url.protocol === "https:" ? "443" : "80"
      return {
        origin: url.protocol + "//" + url.hostname.toLowerCase()
          + (url.port && url.port !== defaultPort ? ":" + url.port : ""),
        path: url.pathname.replace(/\/+$/, "") || "/"
      }
    } catch (_) {
      return null
    }
  }

  function webAppForLocation(page) {
    const sites = []
    for (const entry of DesktopEntries.applications.values) {
      if (!entry.icon) continue
      const command = entry.command
      const launcher = command[0]?.split("/").pop()
      const launchUrl = launcher === "omarchy-launch-webapp" ? command[1]
        : command.find(argument => argument.startsWith("--app="))?.slice(6)
      const site = webLocation(launchUrl)
      if (site?.origin === page.origin) sites.push({entry, path: site.path})
    }

    const matches = sites.filter(site => site.path === "/" || site.path === page.path
      || page.path.startsWith(site.path + "/"))
    if (!matches.length) return sites.length === 1 ? sites[0].entry : null

    matches.sort((a, b) => b.path.length - a.path.length)
    return matches[0].path.length === matches[1]?.path.length ? null : matches[0].entry
  }

  function webAppClass(appId) {
    // Omarchy desktop entries use a chrome- prefix even with other browsers.
    return /^(?:chrome|brave|chromium|vivaldi|msedge)-(.+__.*-[^-]+)$/i
      .exec(appId.toLowerCase())?.[1] ?? ""
  }

  function matchesMediaTitle(windowTitle, trackTitle, appName, isXPost) {
    const title = windowTitle.trim().toLowerCase()
      .replace(/^\(\d+\)\s+/, "")
      .replace(/ [—-] (?:brave(?: origin)?|google chrome|chromium|mozilla firefox|vivaldi|microsoft edge)$/, "")
    if (title === trackTitle || title === trackTitle + " - " + appName.toLowerCase())
      return true
    if (!isXPost) return false

    // X's post title wraps the caption in quotes and can append a t.co link
    // that is absent from the media title.
    const post = /^.+ on (?:x|twitter): (?:"(.+)"|“(.+)”) \/ (?:x|twitter)$/.exec(title)
    if (!post) return false
    const caption = (post[1] ?? post[2]).trim()
    return caption === trackTitle
      || caption.replace(/\s+https:\/\/t\.co\/[a-z0-9]+$/, "") === trackTitle
  }

  function findPlayerWindowAddress(source) {
    if (!source) return ""

    const windows = Hyprland.toplevels.values.filter(window => {
      const client = window.lastIpcObject
      return client?.mapped && !client.hidden && !!window.workspace
    })
    const desktopId = (source.desktopEntry || "").replace(/\.desktop$/, "")
    const busId = source.dbusName.split(".")[3]
    const desktop = desktopId && DesktopEntries.byId(desktopId)
    const browser = browserPlayer(source)
    const webApp = browser ? webAppForPlayer(source) : null
    // Chromium shares one MPRIS player across windows in the same process.
    const instance = browser && /\.instance(\d+)$/.exec(source.dbusName)
    const appIds = [desktopId, desktop?.startupClass, busId, source.identity]
      .map(id => id?.toLowerCase()).filter(id => id)
    const windowIds = window => [window.wayland?.appId,
      window.lastIpcObject.class, window.lastIpcObject.initialClass]
      .map(id => id?.toLowerCase()).filter(id => id)
    let candidates = windows.filter(window => instance
      ? window.lastIpcObject.pid === Number(instance[1])
      : windowIds(window).some(id => appIds.includes(id)))

    const startupClass = webApp?.startupClass?.toLowerCase()
    if (startupClass) {
      const appClass = webAppClass(startupClass)
      const appWindows = (instance ? candidates : windows).filter(window =>
        windowIds(window).some(id =>
          id === startupClass || (appClass && webAppClass(id) === appClass)))
      if (appWindows.length) candidates = appWindows
    }

    const title = source.trackTitle.trim().toLowerCase()
    if (candidates.length > 1 && title) {
      const appName = webApp?.name || source.identity || ""
      const isXPost = /^(?:www\.)?(?:x|twitter)\.com__/.test(
        webAppClass(startupClass || ""))
      candidates = candidates.filter(window => matchesMediaTitle(
        window.title || window.lastIpcObject.title || "", title, appName, isXPost))
    }
    if (candidates.length !== 1) return ""

    const address = String(candidates[0].address).replace(/^0x/i, "")
    return /^[0-9a-f]+$/i.test(address) ? address : ""
  }

  function focusPlayerApp() {
    const address = playerWindowAddress
    if (!address) return
    root.close()
    // Hyprland brings the window's workspace into view, including scratchpads.
    Qt.callLater(function() {
      Hyprland.dispatch(`hl.dsp.focus({ window = "address:0x${address}" })`)
    })
  }

  function siteIcon(sourcePlayer) {
    if (!sourcePlayer || !browserPlayer(sourcePlayer)) return ""

    const page = String(sourcePlayer.metadata?.["xesam:url"] ?? "")
    const origin = /^https:\/\/([a-z0-9.-]+)(?=\/|\?|#|$)/i.exec(page)
    return origin ? "https://" + origin[1].toLowerCase() + "/favicon.ico" : ""
  }

  function artworkIcon(sourcePlayer) {
    const art = String(sourcePlayer?.trackArtUrl ?? "")
    if (art.length <= 4096 && /^(?:https:\/\/|file:\/\/\/)/i.test(art))
      return art
    if (art.length <= 350000 && /^data:image\/(?:png|jpeg|webp);base64,/i.test(art))
      return art
    return ""
  }

  function rememberPlaybackIcon() {
    const playbackSource = playingPlayer ?? recentPlayers[0]
    if (playbackSource && iconPlayer === playbackSource)
      lastPlayedIcon = playbackIcon.shownSource
  }

  onPlayingPlayerChanged: Qt.callLater(rememberPlaybackIcon)
  onIconPlayerChanged: Qt.callLater(rememberPlaybackIcon)

  function toggleIconOnly() {
    const entry = Object.assign({}, settings, {
      id: moduleName,
      iconOnly: !iconOnly
    })
    if (typeof bar?.shell?.updateEntryInline !== "function"
        || bar.shell.updateEntryInline(moduleName, entry)) {
      settings = entry
    }
  }

  function rightBarGap() {
    if (bar?.vertical) return null

    // The public bar API has no section geometry. Use the slots on this
    // surface when available; other placements keep the compact limit.
    let slot = parent
    while (slot && (slot.activeItem !== root || !slot.region)) slot = slot.parent
    if (slot?.region !== "right") return null
    const right = slot.parent
    const surface = right?.parent
    if (right?.region !== "right" || !surface) return null

    const center = surface.children.find(item => item.drawn !== undefined)
    if (!center) return null
    // On notched displays Omarchy puts the groups directly beside each other.
    if (!center.drawn) return 0
    // Find the region inside the centered group, not the duplicate beside
    // the right group that Omarchy uses for notched displays.
    const end = center.children
      .map(section => section.children.find(item => item.region === "centerEnd"))
      .find(item => item)
    if (!end) return null

    // Measure from the fixed right edge and ignore our own slot's width.
    let rightStart = surface.width - right.anchors.rightMargin
    for (const item of right.children) {
      if (item !== slot && item.visible) rightStart -= item.implicitWidth
    }
    return rightStart - (center.x + end.parent.x + end.x + end.width)
  }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  Connections {
    target: Hyprland
    enabled: root.opened

    function onRawEvent(event) {
      if (event.name === "workspacev2" || event.name === "activespecialv2" ||
          event.name === "focusedmonv2") {
        root.close()
      }
    }
  }

  // Track playback even while the panel is closed.
  Instantiator {
    model: root.players
    delegate: Connections {
      required property var modelData
      target: modelData
      function onIsPlayingChanged() { root.updatePlaybackHistory() }
    }
  }

  function updatePlaybackHistory() {
    const names = players.map(p => p.dbusName)
    const nowPlaying = players.filter(p => p.isPlaying).map(p => p.dbusName)
    const started = nowPlaying.filter(name => !playingNames.includes(name))
    playbackHistory = started.concat(playbackHistory.filter(
      name => names.includes(name) && !started.includes(name)))
    playingNames = nowPlaying
  }

  Component.onCompleted: {
    updatePlaybackHistory()
    releaseStatusProcess.running = true
  }

  onUpdateChecksEnabledChanged: {
    releaseStatusTimer.stop()
    if (updateChecksEnabled)
      releaseStatusProcess.running = true
  }

  Timer {
    id: releaseStatusTimer
    interval: 4 * 60 * 60 * 1000
    onTriggered: releaseStatusProcess.running = true
  }

  Process {
    id: releaseStatusProcess
    command: ["python3", decodeURIComponent(
      Qt.resolvedUrl("release_status.py").toString().replace(/^(?:file|qs):\/\//, ""))]
      .concat(root.updateChecksEnabled ? ["--check"] : [])
    stdout: SplitParser {
      onRead: function(line) {
        const result = JSON.parse(line)
        if (result.installed !== undefined) root.installedVersion = result.installed
        else {
          root.updateVersion = result.update
          releaseStatusTimer.interval = result.delay * 1000
        }
      }
    }
    onExited: {
      if (root.updateChecksEnabled) releaseStatusTimer.restart()
    }
  }
  onPlayersChanged: {
    updatePlaybackHistory()
    if (!players.some(p => p.dbusName === selectedPlayer)) selectedPlayer = ""
  }

  // Keep controls on the selected player until the panel closes.
  onOpenedChanged: {
    if (!opened) {
      root.bar?.releasePopout(root)
      selectedPlayer = ""
      hintsVisible = false
      closePlaylistPicker()
      closeSpotifySearch()
      spotifyNoticeTimer.stop()
      spotifyNoticeKey = ""
    } else {
      root.bar?.requestPopout(root)
      root.bar?.notePopoutCard?.(null)
      selectedPlayer = player?.dbusName ?? ""
      spotifyLiked = null
    }
    scheduleSpotifyStatus()
  }

  onSpotifyTrackChanged: {
    spotifyLiked = null
    spotifyNoticeTimer.stop()
    scheduleSpotifyStatus()
  }

  onSpotifySelectedChanged: {
    if (!spotifySelected) closePlaylistPicker()
  }

  onCanSearchSpotifyChanged: if (!canSearchSpotify) closeSpotifySearch()

  onSpotifyQueueActiveChanged: {
    spotifyQueueSession++
    spotifyQueueUnavailable = false
    spotifyQueuePending = false
    spotifyQueueRetriedFor = ""
    spotifyQueueTrackRefresh.stop()
    if (spotifyQueueActive) Qt.callLater(refreshSpotifyQueue)
  }

  onSpotifyItemUriChanged: Qt.callLater(recordSpotifyTrack)

  Timer {
    id: spotifyQueueTrackRefresh
    onTriggered: root.refreshSpotifyQueue()
  }

  function scheduleSpotifyQueueRefill() {
    if (spotifyQueueEntries.length <= spotifyQueueRefillAt) refreshSpotifyQueue()
  }

  function spotifyQueueTail(entries, uri) {
    const index = entries.findIndex(entry => entry.uri === uri)
    if (index < 0 || entries.slice(index + 1).some(entry => entry.uri === uri)) return null
    return entries.slice(index + 1)
  }

  function recordSpotifyTrack() {
    if (!spotifyItemUri) {
      if (spotifyPlayer) return
      spotifyHistory = []
      spotifyQueueSnapshot = null
      spotifyStepAt = 0
      return
    }
    const item = { uri: spotifyItemUri, title: spotifyPlayer.trackTitle.slice(0, 256),
      artist: spotifyPlayer.trackArtist.slice(0, 256) }
    const history = spotifyHistory
    const current = history[history.length - 1]
    if (item.uri === current?.uri) return
    spotifyQueueRetriedFor = ""
    const direction = Date.now() - spotifyStepAt < 3000 ? spotifyStep : 1
    spotifyStepAt = 0
    // Advance known entries with MPRIS while Spotify refreshes its queue.
    const cached = spotifyQueueSnapshot?.current === current?.uri
      ? spotifyQueueSnapshot?.entries ?? [] : []
    if (direction < 0) {
      const knownPrevious = item.uri === spotifyPreviousItem?.uri
      spotifyHistory = knownPrevious ? history.slice(0, -1) : [item]
      spotifyQueueSnapshot = knownPrevious
        ? { current: item.uri, entries: [current, ...cached].slice(0, spotifyQueueLimit) } : null
    } else {
      spotifyHistory = [...history.slice(1 - spotifyQueueLimit), item]
      if (spotifyQueueSnapshot?.current !== item.uri) {
        const remaining = spotifyQueueTail(cached, item.uri)
        spotifyQueueSnapshot = remaining ? { current: item.uri, entries: remaining } : null
      }
    }
    scheduleSpotifyQueueRefill()
    if (current && spotifyQueueActive) spotifyWheelStep(direction)
  }

  function applySpotifyQueue(snapshot, requestedTrack) {
    if (!snapshot) return
    if (snapshot.current === spotifyItemUri) {
      spotifyQueueSnapshot = snapshot
      return
    }

    // A slow response can still extend the buffer if its queue agrees
    // with every forward transition observed since the request started.
    const index = spotifyHistory.indexOf(requestedTrack)
    if (index < 0 || snapshot.current !== requestedTrack.uri) return
    const played = spotifyHistory.slice(index + 1)
    if (played[played.length - 1]?.uri !== spotifyItemUri) return
    const remaining = played.reduce((entries, track) =>
      entries && spotifyQueueTail(entries, track.uri), snapshot.entries)
    if (remaining && remaining.length > spotifyQueueEntries.length)
      spotifyQueueSnapshot = { current: spotifyItemUri, entries: remaining }
  }

  function cyclePlayer(delta) {
    if (players.length < 2) return
    const index = players.indexOf(player)
    selectedPlayer = players[(index + delta + players.length) % players.length].dbusName
  }

  Timer {
    id: pausedSkip
    interval: 3000
    property var skipPlayer: null
    property bool pauseSent: false

    function clear() {
      stop()
      skipPlayer = null
      pauseSent = false
    }

    function restorePause() {
      if (!skipPlayer) return
      if (pauseSent && skipPlayer.playbackState === MprisPlaybackState.Paused) {
        clear()
      } else if (!pauseSent && skipPlayer.playbackState === MprisPlaybackState.Playing
          && skipPlayer.canPause) {
        pauseSent = true
        skipPlayer.pause()
      }
    }

    onTriggered: clear()
  }

  Connections {
    target: pausedSkip.skipPlayer
    function onPlaybackStateChanged() { pausedSkip.restorePause() }
    function onCanPauseChanged() { pausedSkip.restorePause() }
  }

  function transport(action) {
    const source = player
    if (!source) return

    if (action === "playPause") {
      if (pausedSkip.skipPlayer === source) pausedSkip.clear()
      if (source.isPlaying && source.canPause) source.pause()
      else if (!source.isPlaying && source.canPlay) source.play()
      else if (source.canTogglePlaying) source.togglePlaying()
      return
    }

    const previous = action === "previous"
    if (!(previous ? source.canGoPrevious : action === "next" && source.canGoNext))
      return

    if (spotifySelected) {
      spotifyStep = previous ? -1 : 1
      spotifyStepAt = Date.now()
    }

    // Some players report Playing asynchronously after an MPRIS skip.
    if (source.playbackState === MprisPlaybackState.Paused
        || pausedSkip.skipPlayer === source) {
      if (pausedSkip.skipPlayer !== source) {
        pausedSkip.clear()
        pausedSkip.skipPlayer = source
      }
      pausedSkip.restart()
    }

    if (previous) source.previous()
    else source.next()
  }

  function scheduleSpotifyStatus() {
    spotifyStatusTimer.stop()
    spotifyStatusPending = false
    if (opened && spotifyTrack) spotifyStatusTimer.start()
  }

  Timer {
    id: spotifyStatusTimer
    interval: 500
    onTriggered: {
      root.spotifyStatusPending = true
      root.flushSpotifyRequests()
    }
  }

  function flushSpotifyRequests() {
    if (spotifyLibrary.running || spotifyAuthorization.running
        || spotifyQueueProcess.running || spotifyPlaylists.running
        || spotifySearch.running) return
    if (searchRequest) {
      spotifySearch.session = searchSession
      spotifySearch.request = searchRequest
      spotifySearch.command = ["python3", spotifyScript, searchRequest.action,
        "--", JSON.stringify(searchRequest.payload)]
      spotifySearch.running = true
      searchRequest = null
      return
    }
    if (playlistRequest.length) {
      spotifyPlaylists.action = playlistRequest[0]
      spotifyPlaylists.command = ["python3", spotifyScript, ...playlistRequest]
      playlistRequest = []
      spotifyPlaylists.running = true
      return
    }
    if (spotifyTogglePending) {
      const track = spotifyTogglePending
      spotifyTogglePending = ""
      runSpotifyLibrary("toggle", track)
      return
    }
    if (spotifyQueuePending) refreshSpotifyQueue()
    if (opened && spotifyTrack && spotifyStatusPending
        && !spotifyQueuePending && !spotifyQueueProcess.running) {
      spotifyStatusPending = false
      runSpotifyLibrary("status", spotifyTrack)
    }
  }

  function toggleSpotifyTrack() {
    if (!spotifyTrack) {
      spotifyNotice("spotifyNoTrack")
      return
    }
    if (spotifyTogglePending || (spotifyLibrary.running && spotifyLibrary.action === "toggle"))
      return
    spotifyStatusTimer.stop()
    spotifyStatusPending = false
    spotifyTogglePending = spotifyTrack
    flushSpotifyRequests()
  }

  function openPlaylistPicker() {
    if (!spotifyTrack) {
      spotifyNotice("spotifyNoTrack")
      return
    }
    if (playlistRequest.length || spotifyPlaylists.running) return
    playlistTrack = spotifyTrack
    playlistTrackTitle = title || strings.t("untitled")
    playlistRequest = ["playlists"]
    flushSpotifyRequests()
  }

  function closePlaylistPicker() {
    playlistTrack = ""
    playlistEntries = []
    if (playlistRequest[0] === "playlists") playlistRequest = []
  }

  function openSpotifySearch() {
    if (!opened || !canSearchSpotify || searchDevices.length) return
    searchOpen = true
    viewport.contentY = 0
    searchField.forceActiveFocus()
  }

  function closeSpotifySearch() {
    if (!searchOpen) return
    searchSession++
    searchOpen = false
    searchRequest = null
    searchResults = []
    searchMarks = []
    searchIndex = 0
    searchDevices = []
    searchDeviceIndex = 0
    searchDeviceRequest = null
    searchFeedback = ""
    searchQueued = 0
    searchField.clear()
    if (opened) shortcuts.forceActiveFocus()
  }

  function submitSpotifySearch() {
    const query = searchField.text.trim()
    if (!query || searchPlaybackBusy) return
    searchResults = []
    searchIndex = 0
    searchFeedback = ""
    searchQueued = 0
    shortcuts.forceActiveFocus()
    searchRequest = {action: "search", payload: query}
    flushSpotifyRequests()
  }

  function moveSpotifySearch(direction) {
    if (searchDevices.length) {
      const index = Math.max(0, Math.min(
        searchDevices.length - 1, searchDeviceIndex + direction))
      if (index === searchDeviceIndex) return
      searchDeviceIndex = index
    } else {
      if (!searchResults.length) return
      const index = Math.max(0, Math.min(
        searchResults.length - 1, searchIndex + direction))
      if (index === searchIndex) return
      searchIndex = index
    }
    spotifyWheel.roll(direction)
  }

  function toggleSearchMark() {
    if (!searchHighlight || searchBusy) return
    const id = searchHighlight.id
    if (searchMarks.includes(id)) {
      searchMarks = searchMarks.filter(track => track !== id)
    } else if (searchMarks.length < spotifyQueueLimit) {
      searchMarks = [...searchMarks, id]
    } else {
      searchFeedback = "search.markLimit"
      return
    }
    if (searchFeedback === "search.markLimit") searchFeedback = ""
  }

  function submitSearchPlayback(action) {
    if (searchBusy || !searchTracks.length) return
    searchQueued = 0
    runSearchPlayback(action, searchTracks, "")
  }

  function retrySearchPlayback() {
    const device = searchDevices[searchDeviceIndex]
    if (!device || !searchDeviceRequest || searchBusy) return
    const {action, tracks} = searchDeviceRequest
    searchDevices = []
    searchDeviceRequest = null
    runSearchPlayback(action, tracks, device.id)
  }

  function runSearchPlayback(action, tracks, device) {
    searchFeedback = ""
    shortcuts.forceActiveFocus()
    searchRequest = {action, payload: {tracks, device}}
    flushSpotifyRequests()
  }

  function finishSpotifySearch(request, result) {
    if (request.action === "search") {
      if (searchRequest || request.payload !== searchField.text.trim()) return
      searchResults = result.items ?? []
      searchFeedback = result.error ? "search." + result.error
        : searchResults.length ? "" : "search.noResults"
      return
    }
    const completed = result.completed ?? []
    if (request.action === "queue-add" && completed.length) {
      searchQueued += completed.length
      searchMarks = searchMarks.filter(id => !completed.includes(id))
    }
    if (!result.error) {
      if (request.action === "play") closeSpotifySearch()
      return
    }
    if (result.error === "device" && result.devices?.length) {
      searchDevices = result.devices
      searchDeviceIndex = 0
      searchDeviceRequest = {
        action: request.action,
        tracks: request.payload.tracks.filter(id => !completed.includes(id))
      }
    }
    searchFeedback = "search." + result.error
  }

  Process {
    id: spotifySearch
    property int session: 0
    property var request: null
    stdout: StdioCollector { id: searchOutput }

    onExited: function(code, status) {
      Qt.callLater(root.flushSpotifyRequests)
      let result = {error: "failed"}
      if (status === 0 && code === 3) {
        result.error = "reconnect"
      } else if (status === 0 && code === 0) {
        try {
          result = JSON.parse(searchOutput.text)
        } catch (error) {
          console.warn("Now Playing: invalid Spotify search response", error)
        }
      }
      if (request.action !== "search" && root.spotifyQueueActive)
        root.spotifyQueuePending = true
      if (root.searchOpen && session === root.searchSession)
        root.finishSpotifySearch(request, result)
    }
  }

  function addToPlaylist() {
    const entry = playlistList.currentItem?.modelData
    if (!entry || !playlistTrack || !spotifySelected) return
    playlistRequest = ["playlist-add", playlistTrack, entry.id]
    closePlaylistPicker()
    flushSpotifyRequests()
  }

  Process {
    id: spotifyPlaylists
    property string action: ""
    stdout: StdioCollector { id: playlistOutput }
    onExited: function(code, status) {
      Qt.callLater(root.flushSpotifyRequests)
      if (action === "playlists" && !root.playlistTrack) return
      if (status === 0 && code === 0 && action === "playlists") {
        const entries = JSON.parse(playlistOutput.text)
        if (entries.length) {
          root.playlistEntries = entries
          playlistList.currentIndex = 0
          return
        }
        root.closePlaylistPicker()
        root.spotifyNotice("playlistEmpty")
        return
      }
      root.closePlaylistPicker()
      const message = status === 0 && code === 3 ? "playlistReconnect"
        : status === 0 && code === 0 ? "playlistAdded"
        : action === "playlists" ? "playlistLoadFailed" : "playlistAddFailed"
      root.spotifyNotice(message)
    }
  }

  function startSpotifySetup() {
    if (!spotifySetupWindow.visible) {
      clientId.text = ""
      spotifySetupFeedback = spotifyAuthorization.running ? "spotifyAuthorizing" : ""
      spotifySetupWindow.visible = true
      spotifyClientId.running = true
      if (spotifyNeedsSetup) openSpotifyHelp()
    }
    close()
    Qt.callLater(function() { clientId.forceActiveFocus() })
  }

  function openSpotifyHelp() {
    Quickshell.execDetached(["python3", spotifyScript, "setup"])
  }

  function authorizeSpotify() {
    if (!clientId.acceptableInput || spotifyAuthorization.running || spotifyLibrary.running
        || spotifyQueueProcess.running || spotifyPlaylists.running
        || spotifySearch.running) return
    spotifySetupFeedback = "spotifyAuthorizing"
    spotifyAuthorization.command = ["python3", spotifyScript, "authorize", clientId.text]
    spotifyAuthorization.running = true
  }

  function runSpotifyLibrary(action, track) {
    spotifyLibrary.track = track
    spotifyLibrary.action = action
    spotifyLibrary.command = ["python3", spotifyScript, action, track]
    spotifyLibrary.running = true
  }

  function spotifyNotice(key) {
    if (!opened) return
    spotifyNoticeKey = key
    spotifyNoticeTimer.restart()
  }

  function refreshSpotifyQueue() {
    if (!spotifyQueueActive || spotifyQueueUnavailable || Date.now() < spotifyQueueRetryAt) {
      spotifyQueuePending = false
      return
    }
    spotifyQueuePending = true
    if (spotifyQueueProcess.running || spotifyLibrary.running
        || spotifyAuthorization.running || spotifyPlaylists.running
        || spotifySearch.running)
      return
    const now = Date.now()
    const wait = spotifyQueueRequestedAt + 1000 - now
    if (wait > 0) {
      if (!spotifyQueueTrackRefresh.running) {
        spotifyQueueTrackRefresh.interval = wait
        spotifyQueueTrackRefresh.start()
      }
      return
    }
    spotifyQueueTrackRefresh.stop()
    spotifyQueuePending = false
    spotifyQueueRequestedAt = now
    spotifyQueueProcess.session = spotifyQueueSession
    spotifyQueueProcess.requestedTrack = spotifyHistory[spotifyHistory.length - 1]
    spotifyQueueProcess.running = true
  }

  Timer {
    interval: 15000
    repeat: true
    running: root.spotifyQueueActive && !root.spotifyQueueUnavailable
    onTriggered: root.refreshSpotifyQueue()
  }

  Process {
    id: spotifyQueueProcess
    property int session: 0
    property var requestedTrack: null
    command: ["python3", root.spotifyScript, "queue"]
    stdout: StdioCollector { id: spotifyQueueOutput }
    onExited: function(code, status) {
      if (status === 0 && code === 5)
        root.spotifyQueueRetryAt = Date.now() + Number(spotifyQueueOutput.text.trim()) * 1000
      if (root.spotifyQueueActive && session === root.spotifyQueueSession) {
        root.spotifyQueueUnavailable = status === 0 && code === 3
        const snapshot = status === 0 && code === 0 && spotifyQueueOutput.text
          ? JSON.parse(spotifyQueueOutput.text) : null
        root.applySpotifyQueue(snapshot, requestedTrack)
        if (root.spotifyQueueUnavailable) root.spotifyQueueSnapshot = null
        if (root.spotifyQueueEntries.length > root.spotifyQueueRefillAt) {
          spotifyQueueTrackRefresh.stop()
          root.spotifyQueuePending = false
        } else if (snapshot && !root.spotifyQueueEntries.length && root.spotifyItemUri
            && snapshot.current !== root.spotifyItemUri
            && root.spotifyQueueRetriedFor !== root.spotifyItemUri) {
          root.spotifyQueueRetriedFor = root.spotifyItemUri
          root.spotifyQueuePending = true
        }
      } else if (root.spotifyQueueActive) {
        root.spotifyQueuePending = true
      }
      Qt.callLater(root.flushSpotifyRequests)
    }
  }

  Timer {
    id: spotifyNoticeTimer
    interval: 3600
  }

  component MediaIcon: Image {
    id: image
    required property string candidate
    readonly property bool remote: /^https:\/\//i.test(candidate)
    property string downloaded: ""
    property string attempted: ""
    readonly property bool ready: status === Image.Ready

    anchors.fill: parent
    fillMode: Image.PreserveAspectFit
    sourceSize.width: width * 2
    sourceSize.height: height * 2
    source: remote ? downloaded : candidate

    onCandidateChanged: {
      downloaded = ""
      attempted = ""
      if (download.running) download.running = false
      else Qt.callLater(load)
    }

    function load() {
      if (!remote || download.running || attempted === candidate) return
      attempted = candidate
      download.request = candidate
      download.running = true
    }

    Process {
      id: download
      property string request: ""
      command: ["python3", root.imageScript, request]
      stdout: StdioCollector {
        onStreamFinished: {
          if (download.request === image.candidate && image.attempted)
            image.downloaded = text.trim()
        }
      }
      onExited: Qt.callLater(image.load)
    }
  }

  Process {
    id: spotifyClientId
    command: ["python3", root.spotifyScript, "client-id"]
    stdout: StdioCollector {
      onStreamFinished: {
        const savedId = text.trim()
        if (spotifySetupWindow.visible && !clientId.text && /^[a-zA-Z0-9]{32}$/.test(savedId))
          clientId.text = savedId
      }
    }
  }

  Process {
    id: spotifyAuthorization
    onExited: function(code, status) {
      const connected = status === 0 && code === 0
      root.spotifySetupFeedback = connected ? "" : "spotifySetupFailed"
      if (connected) {
        spotifySetupWindow.visible = false
        root.spotifyNeedsSetup = false
        root.spotifyConnected = true
        root.spotifyQueueUnavailable = false
        root.spotifyQueueSnapshot = null
        root.scheduleSpotifyStatus()
      }
      Qt.callLater(root.flushSpotifyRequests)
    }
  }

  Process {
    id: spotifyLibrary
    property string track: ""
    property string action: ""

    onExited: function(code, status) {
      Qt.callLater(root.flushSpotifyRequests)
      root.spotifyNeedsSetup = status === 0 && code === 3
      const confirmed = status === 0 && (code === 0 || code === 4)
      if (confirmed || root.spotifyNeedsSetup) root.spotifyConnected = confirmed
      if (track !== root.spotifyTrack) return
      root.spotifyLiked = confirmed ? code === 0 : null
      if (action === "toggle") {
        if (root.spotifyNeedsSetup && root.opened) {
          Qt.callLater(root.startSpotifySetup)
        } else {
          root.spotifyNotice(confirmed ? (code === 0 ? "spotifySaved" : "spotifyRemoved")
            : "spotifySaveFailed")
        }
      }
    }
  }

  FloatingWindow {
    id: spotifySetupWindow
    visible: false
    title: strings.t("spotifySetupTitle")
    color: Commons.Color.popups.background
    implicitWidth: Style.space(435)
    implicitHeight: setupForm.implicitHeight + Style.space(32)
    minimumSize: Qt.size(implicitWidth, implicitHeight)

    BorderSurface {
      anchors.fill: parent
      color: Commons.Color.popups.background
      borderSpec: popup.borderSpec

      ColumnLayout {
        id: setupForm
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Style.space(16)
        spacing: Style.space(8)

        Keys.onEscapePressed: spotifySetupWindow.visible = false

        Label {
          text: strings.t("spotifySetupTitle")
          font.bold: true
        }

        Label {
          Layout.fillWidth: true
          text: strings.t("spotifyClientIdHint")
          wrapMode: Text.WordWrap
        }

        TextField {
          id: clientId
          Layout.fillWidth: true
          placeholderText: strings.t("spotifyClientId")
          validator: RegularExpressionValidator { regularExpression: /^[a-zA-Z0-9]{32}$/ }
          enabled: !spotifyAuthorization.running
          onAccepted: root.authorizeSpotify()
        }

        RowLayout {
          Control {
            text: strings.t("spotifyConnect")
            focusable: true
            enabled: clientId.acceptableInput && !spotifyAuthorization.running && !spotifyLibrary.running
            onClicked: root.authorizeSpotify()
          }
          Control {
            text: strings.t("spotifyHelp")
            focusable: true
            onClicked: root.openSpotifyHelp()
          }
          Control {
            text: strings.t("spotifyClose")
            focusable: true
            onClicked: spotifySetupWindow.visible = false
          }
        }

        Label {
          Layout.fillWidth: true
          visible: text !== ""
          text: root.spotifySetupFeedback ? strings.t(root.spotifySetupFeedback) : ""
          wrapMode: Text.WordWrap
        }
      }
    }
  }

  function time(seconds) {
    const whole = Math.floor(seconds)
    const remainder = whole % 60
    return Commons.I18n.formatNumber(Math.floor(whole / 60)) + ":"
      + (remainder < 10 ? Commons.I18n.formatNumber(0) : "")
      + Commons.I18n.formatNumber(remainder)
  }

  function isPlaybackStream(node) {
    if (!node?.isStream) return false
    // Match Omarchy's audio pane, including versions exposing a string type.
    return node.isSink || String(node.type).includes("Output")
      || String(node.type) === "AudioOutStream"
  }

  function volumeAppKey(name) {
    return String(name ?? "").toLowerCase().replace(/\.desktop$/, "")
      .replace(/[^a-z0-9]/g, "")
  }

  function streamsForPlayer(sourcePlayer, streams) {
    if (!sourcePlayer) return []

    const busId = sourcePlayer.dbusName.split(".")[3]
    const appKeys = [sourcePlayer.desktopEntry, sourcePlayer.identity, busId]
      .map(volumeAppKey).filter(key => key)
    return streams.filter(node => {
      // PipeWire properties are available only while the node is bound.
      if (!node.ready || !node.audio) return false
      const props = node.properties ?? {}
      return [props["application.id"], props["application.name"],
        props["application.process.binary"], node.name]
        .some(name => appKeys.includes(volumeAppKey(name)))
    })
  }

  PwObjectTracker { objects: root.playbackStreams }
  PwObjectTracker {
    objects: root.opened && root.systemOutput ? [root.systemOutput] : []
  }

  function toggleSystemMute() {
    const audio = systemOutput?.audio
    if (!audio) return

    const muted = !audio.muted
    const percent = Math.round(audio.volume * 100)
    audio.muted = muted
    const icon = muted || percent === 0 ? "volume-muted" : "volume-high"
    Quickshell.execDetached(["omarchy", "osd", "-i", icon, "-p", String(percent)])
  }

  function adjustVolume(step) {
    if (!canVolume) return

    const volume = Math.max(0, Math.min(volumeLimit, volumePercent + step)) / 100
    if (playerStreams.length > 0) {
      playerStreams.forEach(stream => { stream.audio.volume = volume })
    } else {
      player.volume = volume
    }
  }

  function toggleShuffle() {
    if (canShuffle) player.shuffle = !player.shuffle
  }

  function cycleRepeat() {
    if (!canRepeat) return
    switch (player.loopState) {
      case MprisLoopState.None: player.loopState = MprisLoopState.Track; break
      case MprisLoopState.Track: player.loopState = MprisLoopState.Playlist; break
      default: player.loopState = MprisLoopState.None
    }
  }

  Timer {
    id: clock
    property int tick: 0
    interval: 500
    repeat: true
    running: root.opened && root.playing && !!root.player?.positionSupported
    triggeredOnStart: true
    onTriggered: tick++
  }

  Row {
    id: barRow
    anchors.centerIn: parent
    spacing: Style.space(6)
    Item {
      id: playbackIcon
      width: Style.space(16)
      height: width
      anchors.verticalCenter: parent.verticalCenter

      readonly property string shownSource: favicon.ready ? String(favicon.source)
        : appIcon.ready ? String(appIcon.source)
        : artwork.ready ? String(artwork.source) : ""
      onShownSourceChanged: Qt.callLater(root.rememberPlaybackIcon)

      MediaIcon {
        id: favicon
        candidate: root.sourceFavicon
        visible: !!root.iconPlayer && ready
      }

      MediaIcon {
        id: appIcon
        candidate: root.sourceIcon
        visible: !!root.iconPlayer && !favicon.ready && ready
      }

      MediaIcon {
        id: artwork
        candidate: appIcon.status === Image.Null || appIcon.status === Image.Error
          ? root.sourceArtwork : ""
        visible: !!root.iconPlayer && !favicon.ready && !appIcon.ready && ready
      }

      Image {
        id: previousIcon
        anchors.fill: parent
        source: root.iconPlayer ? "" : root.lastPlayedIcon
        fillMode: Image.PreserveAspectFit
        sourceSize.width: width * 2
        sourceSize.height: height * 2
      }

      Label {
        anchors.centerIn: parent
        visible: root.iconPlayer ? !playbackIcon.shownSource
          : previousIcon.status !== Image.Ready
        color: root.barForeground
        text: "󰝚"
      }
    }
    Label {
      visible: !root.iconOnly && !root.bar?.vertical && text !== "" && width > 0
      anchors.verticalCenter: parent.verticalCenter
      width: Math.min(implicitWidth, root.barLabelLimit)
      elide: Text.ElideRight
      textFormat: Text.PlainText
      color: root.barForeground
      text: [root.title, root.artist].filter(value => value).join(" — ")
    }
  }

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onClicked: mouse => {
      if (mouse.button === Qt.RightButton) root.toggleIconOnly()
      else root.toggle()
    }
  }

  PanelWindow {
    id: popup
    screen: root.QsWindow.window?.screen ?? null
    visible: root.opened
    color: "transparent"
    WlrLayershell.namespace: "omarchy-now-playing"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: !visible ? WlrKeyboardFocus.None
      : focusPrime.running ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

    // Like the single-window Quake console, fill the top half of the usable
    // height and center a 2:1 card within the usable width. The compositor
    // subtracts reserved areas (such as the bar) from this overlay.
    exclusionMode: ExclusionMode.Normal
    anchors { top: true; bottom: true; left: true; right: true }

    readonly property var borderSpec: Border.surfaceSpec("popups", "border",
      Commons.Color.popups.border, Math.max(1, Style.space(2)))

    onVisibleChanged: {
      if (visible) {
        viewport.contentY = 0
        focusPrime.restart()
        Qt.callLater(function() {
          if (popup.visible) shortcuts.forceActiveFocus()
        })
      } else {
        focusPrime.stop()
      }
    }

    Timer {
      id: focusPrime
      interval: 75
    }

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.AllButtons
      onClicked: root.close()
    }

    Variants {
      model: popup.visible ? Quickshell.screens : []

      delegate: Component {
        PanelWindow {
          required property var modelData
          screen: modelData
          visible: popup.visible && modelData.name !== popup.screen?.name
          color: "transparent"
          exclusionMode: ExclusionMode.Normal
          anchors { top: true; bottom: true; left: true; right: true }
          WlrLayershell.namespace: "omarchy-now-playing-dismiss"
          WlrLayershell.layer: WlrLayer.Overlay
          WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

          MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: root.close()
          }
        }
      }
    }

    BorderSurface {
      id: card
      width: Math.min(parent.width, height * 2)
      height: Math.floor(parent.height / 2)
      x: Math.floor((parent.width - width) / 2)
      color: Commons.Color.popups.background
      borderSpec: popup.borderSpec
      radius: Style.cornerRadius
      padding: Style.spacing.popupPadding

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
      }
    }

    Item {
      id: shortcuts
      anchors.fill: card
      anchors.topMargin: card.contentTopInset
      anchors.rightMargin: card.contentRightInset
      anchors.bottomMargin: card.contentBottomInset
      anchors.leftMargin: card.contentLeftInset
      LayoutMirroring.enabled: Commons.I18n.rightToLeft
      LayoutMirroring.childrenInherit: true

      Keys.onPressed: function(event) {
        // Consume the initial press even when it dismisses the panel.
        event.accepted = true
        const modifiers = event.modifiers & (Qt.ShiftModifier | Qt.ControlModifier
          | Qt.AltModifier | Qt.MetaModifier | Qt.GroupSwitchModifier)
        const shifted = modifiers === Qt.ShiftModifier
        const toggleHelp = event.text === "?"
          && (modifiers === Qt.NoModifier || shifted)
        const dismissHelp = (event.key === Qt.Key_Escape || event.key === Qt.Key_Q)
          && modifiers === Qt.NoModifier

        if (root.searchOpen) {
          if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab
              || searchField.activeFocus) {
            event.accepted = false
            return
          }
          const plain = modifiers === Qt.NoModifier
          const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter
          if (plain && event.key === Qt.Key_Escape && !event.isAutoRepeat)
            root.closeSpotifySearch()
          else if (plain && (event.key === Qt.Key_J || event.key === Qt.Key_Down))
            root.moveSpotifySearch(1)
          else if (plain && (event.key === Qt.Key_K || event.key === Qt.Key_Up))
            root.moveSpotifySearch(-1)
          else if (!event.isAutoRepeat) {
            if (root.searchDevices.length) {
              if (plain && enter) root.retrySearchPlayback()
            } else if (shifted && event.key === Qt.Key_S
                && root.searchFeedback === "search.reconnect") {
              root.startSpotifySetup()
            } else if (plain && event.key === Qt.Key_F) {
              root.openSpotifySearch()
            } else if (plain && event.key === Qt.Key_Space) {
              root.toggleSearchMark()
            } else if ((plain || shifted) && enter) {
              root.submitSearchPlayback(shifted ? "queue-add" : "play")
            }
          }
          return
        }

        if (root.playlistTrack) {
          if (modifiers !== Qt.NoModifier) return
          if (dismissHelp && !event.isAutoRepeat) root.closePlaylistPicker()
          else if (event.key === Qt.Key_Down || event.key === Qt.Key_J)
            playlistList.incrementCurrentIndex()
          else if (event.key === Qt.Key_Up || event.key === Qt.Key_K)
            playlistList.decrementCurrentIndex()
          else if (!event.isAutoRepeat
              && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter))
            root.addToPlaylist()
          return
        }

        if (root.hintsVisible) {
          if (toggleHelp || dismissHelp) {
            if (!event.isAutoRepeat) root.hintsVisible = false
          } else if (modifiers === Qt.NoModifier
              && (event.key === Qt.Key_J || event.key === Qt.Key_K)) {
            const step = Style.space(32) * (event.key === Qt.Key_J ? 1 : -1)
            helpViewport.cancelFlick()
            helpViewport.contentY = Math.max(0, Math.min(
              helpViewport.contentY + step,
              helpViewport.contentHeight - helpViewport.height))
          }
          return
        }

        if (toggleHelp) {
          if (!event.isAutoRepeat) {
            helpViewport.contentY = 0
            root.hintsVisible = true
          }
          return
        }
        // A held dismiss key must not also close the underlying widget.
        if (dismissHelp && event.isAutoRepeat) return

        switch (event.key) {
          case Qt.Key_Shift:
          case Qt.Key_Control:
          case Qt.Key_Alt:
          case Qt.Key_AltGr:
          case Qt.Key_Meta:
          case Qt.Key_Super_L:
          case Qt.Key_Super_R:
            return
        }

        const alt = modifiers === Qt.AltModifier
        if ((modifiers === Qt.NoModifier || shifted || alt)
            && (event.key === Qt.Key_H || event.key === Qt.Key_L)) {
          const direction = Util.readingKey(event, true) === Qt.Key_Left ? -1 : 1
          const seconds = alt ? root.seekAltStep
            : shifted ? root.seekShiftStep : root.seekStep
          if (root.canSeek) root.player.seek(direction * seconds)
          return
        }

        if (modifiers === Qt.NoModifier || shifted) {
          if (event.text === "-" || event.text === "+" || event.text === "=") {
            root.adjustVolume(event.text === "-" ? -5 : 5)
            return
          }
          if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
            root.switchPanel(shifted || event.key === Qt.Key_Backtab ? -1 : 1)
            return
          }
          if (event.key === Qt.Key_J || event.key === Qt.Key_K) {
            const next = event.key === Qt.Key_J
            if (shifted) root.cyclePlayer(next ? 1 : -1)
            else if (!event.isAutoRepeat) root.transport(next ? "next" : "previous")
            return
          }
          if (shifted && event.key === Qt.Key_S && root.spotifySelected) {
            if (!event.isAutoRepeat) root.startSpotifySetup()
            return
          }
          if (shifted && event.key === Qt.Key_A && root.spotifySelected) {
            if (!event.isAutoRepeat) root.openPlaylistPicker()
            return
          }
        }

        if (modifiers === Qt.NoModifier) {
          switch (Util.readingKey(event, false)) {
            case Qt.Key_Left: if (root.canSeek) root.player.seek(-5); return
            case Qt.Key_Right: if (root.canSeek) root.player.seek(5); return
          }
          switch (event.key) {
            case Qt.Key_Down: root.cyclePlayer(1); return
            case Qt.Key_Up: root.cyclePlayer(-1); return
            case Qt.Key_Space:
            case Qt.Key_Return:
            case Qt.Key_Enter:
              if (root.canToggle && !event.isAutoRepeat) root.transport("playPause")
              return
            case Qt.Key_P: root.transport("previous"); return
            case Qt.Key_N: root.transport("next"); return
            case Qt.Key_M:
              if (!event.isAutoRepeat) root.toggleSystemMute()
              return
            case Qt.Key_O:
              if (!event.isAutoRepeat) root.focusPlayerApp()
              return
            case Qt.Key_F:
              if (root.canSearchSpotify) {
                if (!event.isAutoRepeat) root.openSpotifySearch()
                return
              }
              break
            case Qt.Key_A:
              if (root.spotifySelected) {
                if (!event.isAutoRepeat) root.toggleSpotifyTrack()
                return
              }
              break
            case Qt.Key_S: root.toggleShuffle(); return
            case Qt.Key_R: root.cycleRepeat(); return
          }
        }
        root.close()
      }

      Flickable {
        id: viewport
        anchors { top: parent.top; left: parent.left; right: parent.right }
        anchors.bottom: versionFooter.visible ? versionFooter.top : parent.bottom
        anchors.bottomMargin: versionFooter.visible ? Style.space(4) : 0
        clip: true
        contentWidth: width
        contentHeight: content.implicitHeight
        flickableDirection: Flickable.VerticalFlick
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
      }

      Row {
        id: versionFooter
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        spacing: Style.space(4)
        visible: root.installedVersion !== "" && !root.hintsVisible
          && root.playlistTrack === "" && !root.searchOpen

        Text {
          textFormat: Text.PlainText
          text: strings.t("release.installed").arg(root.installedVersion)
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          anchors.verticalCenter: parent.verticalCenter
        }

        Text {
          id: updateIcon
          visible: root.updateChecksEnabled && root.updateVersion !== ""
          textFormat: Text.PlainText
          text: "󰚰"
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          anchors.verticalCenter: parent.verticalCenter
          Accessible.name: strings.t("release.available").arg(root.updateVersion)
          QtControls.ToolTip.visible: updateHover.hovered
          QtControls.ToolTip.text: updateIcon.Accessible.name

          HoverHandler { id: updateHover }
        }
      }

      ColumnLayout {
        id: content
        parent: viewport.contentItem
        width: viewport.width
        spacing: Style.space(8)

        Item {
          Layout.fillWidth: true
          visible: root.canSearchSpotify
          implicitHeight: Math.max(searchButton.implicitHeight,
            searchField.implicitHeight)

          Item {
            anchors.left: parent.left
            width: root.searchOpen ? parent.width : searchButton.implicitWidth
            height: parent.height
            clip: true

            Behavior on width {
              NumberAnimation {
                duration: Style.duration(root.searchOpen ? 180 : 120)
                easing.type: Easing.OutCubic
              }
            }

            Control {
              id: searchButton
              anchors.fill: parent
              visible: !root.searchOpen
              iconText: "󰍉"
              text: "f"
              tooltipText: strings.t("help.spotifySearch")
              onClicked: root.openSpotifySearch()
            }

            TextField {
              id: searchField
              anchors.fill: parent
              visible: root.searchOpen
              enabled: !root.searchDevices.length
              readOnly: root.searchPlaybackBusy
              maximumLength: 256
              selectByMouse: true
              foreground: root.foreground
              placeholderText: strings.t("search.placeholder")
              Accessible.name: strings.t("help.spotifySearch")
              onTextEdited: {
                root.searchResults = []
                root.searchIndex = 0
                root.searchFeedback = ""
                root.searchQueued = 0
              }
              onAccepted: root.submitSpotifySearch()
              Keys.onEscapePressed: event => {
                if (!event.isAutoRepeat) root.closeSpotifySearch()
              }
            }
          }
        }

        Item {
          id: spotifyWheel
          Layout.fillWidth: true
          // Keep the shared track and controls in place across sources.
          implicitHeight: trackRows.implicitHeight
          clip: true

          readonly property real rowHeight: Style.space(40)
          readonly property real columnGap: Style.space(12)
          readonly property real trackWidth: waveform.visible
            ? Math.min(width - columnGap - Style.space(72), titleWidth)
            : width
          readonly property real titleWidth: {
            const widths = items.map((track, index) => {
              const metrics = index === 1 ? currentTitleMetrics : queuedTitleMetrics
              return (track?.title ?? "").split("\n").reduce((widest, line) =>
                Math.max(widest, metrics.advanceWidth(line)), 0)
            })
            return Math.max(Style.space(80),
              Math.ceil(Math.max(...widths)) + Style.space(4))
          }
          readonly property var searchItems: root.searchDevices.length
            ? root.searchDevices : root.searchResults
          readonly property int searchCursor: root.searchDevices.length
            ? root.searchDeviceIndex : root.searchIndex
          readonly property var items: root.searchOpen
            ? [searchItems[searchCursor - 1], searchItems[searchCursor],
                searchItems[searchCursor + 1]]
            : [
                root.spotifySelected ? root.spotifyPreviousItem : null,
                { title: root.title || strings.t(root.player ? "untitled" : "empty"),
                  artist: root.artist },
                root.spotifySelected ? root.spotifyQueueEntries[0] : null
              ]
          property real offset: 0

          visible: !root.searchOpen || searchItems.length > 0

          function roll(direction) {
            wheelRoll.stop()
            offset = direction * rowHeight
            wheelRoll.start()
          }

          FontMetrics {
            id: queuedTitleMetrics
            font.family: root.bar?.fontFamily ?? Style.font.family
            font.pixelSize: Style.font.subtitle
          }

          FontMetrics {
            id: currentTitleMetrics
            font.family: queuedTitleMetrics.font.family
            font.pixelSize: queuedTitleMetrics.font.pixelSize
            font.bold: true
          }

          Connections {
            target: root
            function onSpotifyWheelStep(direction) {
              if (!root.searchOpen) spotifyWheel.roll(direction)
            }
            function onSpotifySelectedChanged() {
              wheelRoll.stop()
              spotifyWheel.offset = 0
            }
            function onSearchOpenChanged() { onSpotifySelectedChanged() }
          }

          NumberAnimation {
            id: wheelRoll
            target: spotifyWheel
            property: "offset"
            to: 0
            duration: Style.duration(220)
            easing.type: Easing.OutCubic
          }

          Column {
            id: trackRows
            width: spotifyWheel.trackWidth
            y: spotifyWheel.offset

            Repeater {
              model: spotifyWheel.items.length

              delegate: Item {
                id: wheelRow
                required property int index
                readonly property var track: spotifyWheel.items[index]
                readonly property bool marked: root.searchOpen
                  && !root.searchDevices.length && !!track
                  && root.searchMarks.includes(track.id)
                readonly property real distance: Math.min(1.5, Math.abs(
                  index - 1 + spotifyWheel.offset / spotifyWheel.rowHeight))
                width: trackRows.width
                height: Math.max(spotifyWheel.rowHeight, trackText.implicitHeight)
                opacity: 1 - 0.55 * distance
                scale: 1 - 0.14 * distance
                transformOrigin: Item.Left

                Column {
                  id: trackText
                  anchors.verticalCenter: parent.verticalCenter
                  width: parent.width

                  Label {
                    width: parent.width
                    font: wheelRow.index === 1
                      ? currentTitleMetrics.font : queuedTitleMetrics.font
                    wrapMode: root.searchOpen ? Text.NoWrap : Text.Wrap
                    elide: root.searchOpen ? Text.ElideRight : Text.ElideNone
                    text: (wheelRow.marked ? "✓ " : "") + (wheelRow.track?.title ?? "")
                  }
                  Label {
                    width: parent.width
                    font.pixelSize: Style.font.caption
                    elide: Text.ElideRight
                    text: wheelRow.track?.artist || " "
                  }
                }

                MouseArea {
                  anchors.fill: parent
                  enabled: root.searchOpen && !!wheelRow.track && !root.searchBusy
                  cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                  onClicked: {
                    const direction = wheelRow.index - 1
                    if (direction) {
                      shortcuts.forceActiveFocus()
                      root.moveSpotifySearch(direction)
                    } else if (root.searchDevices.length) {
                      root.retrySearchPlayback()
                    } else {
                      root.submitSearchPlayback("play")
                    }
                  }
                }
              }
            }
          }

          Canvas {
            id: waveform
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: visible
              ? spotifyWheel.width - spotifyWheel.trackWidth
                - spotifyWheel.columnGap
              : 0
            height: Style.space(108)
            visible: !root.searchOpen && !!root.player
              && parent.width >= Style.space(240)

            readonly property bool active: visible && root.opened
            readonly property color accent: Commons.Color.accent
            readonly property color middleColor: offsetHue(accent, 0.055)
            readonly property color outerColor: offsetHue(accent, -0.065)
            readonly property real strokeWidth: Style.space(1.5)
            readonly property int cycleDuration: Style.duration(3400)
            readonly property var strandMotion: [
              { waveSpan: 3.2, waveRate: 1, rippleSpan: 5.6, rippleRate: -2 },
              { waveSpan: 4.4, waveRate: -2, rippleSpan: 7.2, rippleRate: -1 },
              { waveSpan: 4, waveRate: -1, rippleSpan: 6, rippleRate: -2 },
              { waveSpan: 4.9, waveRate: 1, rippleSpan: 5.2, rippleRate: 2 },
              { waveSpan: 3.7, waveRate: 2, rippleSpan: 7.6, rippleRate: -1 }
            ]
            property real phase: 0
            property real amplitude: root.playing ? 1 : 0

            onPhaseChanged: requestPaint()
            onAmplitudeChanged: requestPaint()
            onAccentChanged: requestPaint()
            onStrokeWidthChanged: requestPaint()
            onCycleDurationChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onActiveChanged: if (active) requestPaint()

            NumberAnimation on phase {
              running: waveform.active
                && waveform.cycleDuration > 0
                && (root.playing || waveform.amplitude > 0)
              from: 0
              to: 2 * Math.PI
              duration: waveform.cycleDuration
              loops: Animation.Infinite
            }

            Behavior on amplitude {
              enabled: waveform.active
              NumberAnimation {
                duration: Style.duration(300)
                easing.type: Easing.OutCubic
              }
            }

            function offsetHue(color, offset) {
              const hue = color.hslSaturation > 0 ? color.hslHue : 0.58
              const lightness = Math.max(0.1, Math.min(0.9, color.hslLightness))
              return Qt.hsla((hue + offset + 1) % 1,
                Math.max(color.hslSaturation, 0.25), lightness, color.a)
            }

            function curveX(progress) {
              return strokeWidth + progress * (width - 2 * strokeWidth)
            }

            function curveY(progress, strand, wavePhase = phase) {
              const envelope = Math.pow(Math.sin(progress * Math.PI), 2)
              const motion = strandMotion[strand + 2]
              const wave = Math.sin(progress * motion.waveSpan * Math.PI
                + wavePhase * motion.waveRate + strand * 0.8)
              const ripple = Math.sin(progress * motion.rippleSpan * Math.PI
                + wavePhase * motion.rippleRate + strand)
              return height / 2 + Style.space(76)
                * (envelope * strand * 0.035
                  + amplitude * (0.30 * wave + 0.12 * ripple))
            }

            function drawCurve(ctx, strand, color, opacity, thickness) {
              ctx.beginPath()
              ctx.strokeStyle = Qt.alpha(color, opacity)
              ctx.lineWidth = thickness
              const samples = 48

              for (let i = 0; i <= samples; i++) {
                const progress = i / samples
                const x = curveX(progress)
                const y = curveY(progress, strand)
                if (i === 0) ctx.moveTo(x, y)
                else ctx.lineTo(x, y)
              }

              ctx.stroke()
            }

            function drawSparks(ctx, progress) {
              // Reconstruct each particle from its launch time. The trail
              // follows the same ballistic path as the glowing tip.
              const gravity = Style.space(34)
              for (let i = 0; i < 72; i++) {
                const burst = Math.floor(i / 6)
                const launch = 0.06 + burst * 0.067 + (i % 6) * 0.003
                const lifetime = 0.07 + (i * 11 % 17) * 0.006
                const age = (progress - launch) / lifetime
                if (age <= 0 || age >= 1) continue

                const angle = -0.95 + (i * 53 % 210) * Math.PI / 105
                const speed = Style.space(30 + i * 17 % 55)
                const velocityX = speed * Math.cos(angle)
                const velocityY = speed * Math.sin(angle)
                const launchX = curveX(launch)
                const launchY = curveY(launch, 0, launch * 2 * Math.PI)
                const tailAge = Math.max(0, age - 0.22 - (i % 4) * 0.045)
                const tailX = launchX + velocityX * tailAge
                const tailY = launchY + velocityY * tailAge
                  + gravity * tailAge * tailAge
                const x = launchX + velocityX * age
                const y = launchY + velocityY * age + gravity * age * age
                const heat = Math.pow(Math.min(1, (1 - age) / 0.82), 0.55)
                const opacity = amplitude * (1 - age * age)
                const tip = Qt.rgba(1, 0.21 + 0.79 * heat,
                  Math.pow(heat, 3), opacity)
                const trail = ctx.createLinearGradient(tailX, tailY, x, y)
                trail.addColorStop(0, Qt.alpha("#cb2500", 0))
                trail.addColorStop(0.36, Qt.alpha("#ff6500", opacity * 0.8))
                trail.addColorStop(1, tip)

                ctx.beginPath()
                ctx.moveTo(tailX, tailY)
                const mid = (tailAge + age) / 2
                ctx.quadraticCurveTo(launchX + velocityX * mid,
                  launchY + velocityY * mid + gravity * tailAge * age, x, y)
                ctx.lineWidth = strokeWidth * (2.4 - age)
                ctx.strokeStyle = trail
                ctx.stroke()

                ctx.beginPath()
                ctx.arc(x, y, strokeWidth * (1.85 - age), 0, 2 * Math.PI)
                ctx.fillStyle = tip
                ctx.fill()
              }
            }

            function drawCharge(ctx, progress) {
              const start = Math.max(0, progress - 0.12)
              const end = Math.min(1, progress + 0.08)
              const center = (progress - start) / (end - start)
              const intensity = amplitude * Math.sin(progress * Math.PI)
                * (0.82 + 0.18 * Math.cos(phase * 12))
              const gradient = ctx.createLinearGradient(
                curveX(start), 0, curveX(end), 0)
              gradient.addColorStop(0, Qt.alpha(accent, 0))
              gradient.addColorStop(center, Qt.alpha(accent, intensity * 0.6))
              gradient.addColorStop(1, Qt.alpha(accent, 0))

              ctx.beginPath()
              const samples = 16
              ctx.moveTo(curveX(start), curveY(start, 0))
              for (let i = 1; i <= samples; i++) {
                const point = start + (end - start) * i / samples
                ctx.lineTo(curveX(point), curveY(point, 0))
              }
              ctx.strokeStyle = gradient
              ctx.lineWidth = strokeWidth * 5
              ctx.stroke()

              gradient.addColorStop(center, Qt.alpha("#fff8e6", intensity))
              ctx.strokeStyle = gradient
              ctx.lineWidth = strokeWidth * 1.8
              ctx.stroke()
            }

            function drawHighlight(ctx, progress) {
              const flash = Math.pow(0.5 + 0.5 * Math.cos(
                (progress - 0.06) * 2 * Math.PI / 0.067), 5)
              const opacity = amplitude * Math.sin(progress * Math.PI)
              const radius = strokeWidth * (6 + 5 * flash)
              const x = curveX(progress)
              const y = curveY(progress, 0)
              const halo = ctx.createRadialGradient(x, y, 0, x, y, radius)
              halo.addColorStop(0, Qt.alpha("#ffffff", opacity))
              halo.addColorStop(0.25, Qt.alpha("#bceaff", opacity * 0.9))
              halo.addColorStop(0.55, Qt.alpha("#2cb7ff", opacity * 0.65))
              halo.addColorStop(1, Qt.alpha(accent, 0))

              ctx.beginPath()
              ctx.arc(x, y, radius, 0, 2 * Math.PI)
              ctx.fillStyle = halo
              ctx.fill()
              ctx.beginPath()
              ctx.arc(x, y, strokeWidth * (1.5 + flash), 0, 2 * Math.PI)
              ctx.fillStyle = Qt.alpha("#ffffff", opacity)
              ctx.fill()
            }

            onPaint: {
              if (width <= 0 || height <= 0) return
              const ctx = getContext("2d")
              ctx.clearRect(0, 0, width, height)
              ctx.lineCap = "round"

              drawCurve(ctx, -2, outerColor, 0.14, strokeWidth)
              drawCurve(ctx, 2, outerColor, 0.20, strokeWidth)
              drawCurve(ctx, -1, middleColor, 0.32, strokeWidth)
              drawCurve(ctx, 1, middleColor, 0.55, strokeWidth)
              drawCurve(ctx, 0, accent, 0.88, 1.4 * strokeWidth)
              if (cycleDuration > 0 && amplitude > 0) {
                const progress = phase / (2 * Math.PI)
                if (root.playing) {
                  drawCharge(ctx, progress)
                  drawSparks(ctx, progress)
                }
                drawHighlight(ctx, progress)
              }
            }
          }
        }

        ColumnLayout {
          Layout.fillWidth: true
          visible: root.searchOpen
          spacing: Style.space(5)

          Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            visible: text !== ""
            text: root.searchBusy ? strings.t("search.working")
              : root.searchDevices.length ? strings.t("search.chooseDevice")
              : root.searchFeedback === "search.markLimit"
                ? strings.t(root.searchFeedback)
                  .arg(Commons.I18n.formatNumber(root.spotifyQueueLimit))
              : root.searchFeedback ? strings.t(root.searchFeedback)
              : !root.searchResults.length ? strings.t("search.start") : ""
          }

          Label {
            visible: root.searchQueued > 0
            text: strings.tn("search.queued", root.searchQueued)
              .arg(Commons.I18n.formatNumber(root.searchQueued))
          }

          Control {
            visible: root.searchFeedback === "search.reconnect"
            text: strings.t("spotifyReconnectButton")
            focusable: visible
            onClicked: root.startSpotifySetup()
          }

          Control {
            visible: !root.searchDevices.length && root.searchTracks.length > 0
            enabled: !root.searchBusy
            focusable: visible
            text: strings.tn("search.queue", root.searchTracks.length)
              .arg(Commons.I18n.formatNumber(root.searchTracks.length))
            onClicked: root.submitSearchPlayback("queue-add")
          }

          Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            visible: !!root.searchResults.length || !!root.searchDevices.length
            text: strings.t(root.searchDevices.length ? "search.deviceKeys"
              : "search.resultKeys")
            font.pixelSize: Style.font.caption
          }
        }

        Label {
          Layout.fillWidth: true
          visible: !root.searchOpen && !!root.player
          elide: Text.ElideRight
          textFormat: Text.PlainText
          text: root.player?.trackAlbum.slice(0, 256) || " "
        }

        RowLayout {
          Layout.fillWidth: true
          visible: !root.searchOpen && !!root.player
          Label {
            text: root.players.length <= 1 ? strings.t("player")
              : strings.t("playerCount")
              .arg(Commons.I18n.formatNumber(root.players.indexOf(root.player) + 1))
              .arg(Commons.I18n.formatNumber(root.players.length))
          }
          Item {
            implicitWidth: Style.space(16)
            implicitHeight: implicitWidth

            Image {
              id: panelPlayerIcon
              anchors.fill: parent
              source: root.opened ? playbackIcon.shownSource : ""
              fillMode: Image.PreserveAspectFit
              sourceSize.width: width * 2
              sourceSize.height: height * 2
            }
            Label {
              anchors.centerIn: parent
              visible: panelPlayerIcon.status !== Image.Ready
              text: "󰝚"
            }
          }
          Label {
            Layout.fillWidth: true
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: root.player?.identity.slice(0, 128) ?? ""
          }
          Control {
            enabled: !!root.playerWindowAddress
            iconText: "󰏌"
            text: "o"
            tooltipText: strings.t("help.focusApp")
            onClicked: root.focusPlayerApp()
          }
          Control {
            visible: root.players.length > 1
            iconText: "↑"
            text: "K"
            tooltipText: strings.t("help.previousPlayer")
            onClicked: root.cyclePlayer(-1)
          }
          Control {
            visible: root.players.length > 1
            iconText: "↓"
            text: "J"
            tooltipText: strings.t("help.nextPlayer")
            onClicked: root.cyclePlayer(1)
          }
        }

        RowLayout {
          Layout.fillWidth: true
          visible: !root.searchOpen && !!root.player
          spacing: Style.space(6)
          readonly property bool showTimeline:
            root.length > 0 && !!root.player?.positionSupported

          Label {
            text: root.time(root.position)
            font.pixelSize: Style.font.caption
            opacity: root.player?.positionSupported ? 1 : 0
          }

          Rectangle {
            Layout.fillWidth: true
            implicitHeight: Style.space(8)
            opacity: parent.showTimeline ? 1 : 0
            enabled: opacity > 0
            radius: height / 2
            color: Qt.alpha(root.foreground, 0.2)

            Rectangle {
              width: root.length > 0
                ? parent.width * Math.min(1, root.position / root.length) : 0
              height: parent.height
              radius: parent.radius
              gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop {
                  position: 0
                  color: Qt.alpha(Commons.Color.accent, 0.55)
                }
                GradientStop {
                  position: 1
                  color: Commons.Color.accent
                }
              }
            }

            MouseArea {
              anchors.fill: parent
              enabled: root.canSeek
              cursorShape: Qt.PointingHandCursor
              onClicked: mouse => {
                root.player.position = root.length * mouse.x / width
              }
            }
          }

          Label {
            text: root.time(root.length)
            font.pixelSize: Style.font.caption
            opacity: parent.showTimeline ? 1 : 0
          }
        }

        Flickable {
          visible: !root.searchOpen && !!root.player
          Layout.fillWidth: true
          implicitHeight: playbackControls.implicitHeight
          contentWidth: Math.max(width, playbackControls.implicitWidth)
          contentHeight: height
          flickableDirection: Flickable.HorizontalFlick
          boundsBehavior: Flickable.StopAtBounds
          interactive: contentWidth > width
          clip: interactive

          Row {
            id: playbackControls
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Style.space(5)

            Control {
              iconText: Commons.I18n.rightToLeft ? "󰒭" : "󰒮"
              text: "k"
              tooltipText: strings.t("previous")
              enabled: !!root.player?.canGoPrevious
              onClicked: root.transport("previous")
            }

            Repeater {
              model: [-root.seekShiftStep, -root.seekStep, -root.seekAltStep]
              SeekControl { seconds: modelData }
            }

            Control {
              iconText: root.playing ? "󰏤" : "󰐊"
              text: "␣"
              tooltipText: strings.t(root.playing ? "pause" : "play")
              width: Math.max(implicitWidth, alternatePlaybackLabel.implicitWidth)
              enabled: root.canToggle
              onClicked: root.transport("playPause")
            }
            Control {
              id: alternatePlaybackLabel
              visible: false
              iconText: root.playing ? "󰐊" : "󰏤"
              text: "␣"
            }

            Repeater {
              model: [root.seekAltStep, root.seekStep, root.seekShiftStep]
              SeekControl { seconds: modelData }
            }

            Control {
              iconText: Commons.I18n.rightToLeft ? "󰒮" : "󰒭"
              text: "j"
              tooltipText: strings.t("next")
              enabled: !!root.player?.canGoNext
              onClicked: root.transport("next")
            }
          }
        }

        Label {
          Layout.alignment: Qt.AlignHCenter
          visible: !root.searchOpen && !!root.player
          opacity: root.canVolume ? 1 : 0
          text: strings.t("volume")
            .arg(Commons.I18n.formatNumber(root.volumePercent))
        }

        RowLayout {
          Layout.fillWidth: true
          visible: !root.searchOpen && !!root.player
          opacity: root.canVolume ? 1 : 0
          enabled: root.canVolume
          spacing: Style.space(6)

          Control {
            iconText: "−"
            verticalPadding: Style.space(2)
            tooltipText: strings.t("help.lowerVolume")
            enabled: root.volumePercent > 0
            onClicked: root.adjustVolume(-5)
          }

          Rectangle {
            id: volumeTrack
            Layout.fillWidth: true
            implicitHeight: Style.space(8)
            radius: height / 2
            color: Qt.alpha(root.foreground, 0.2)

            readonly property real fullWidth: width * 100 / root.volumeLimit
            readonly property real fillWidth: width
              * Math.max(0, Math.min(root.volumePercent, root.volumeLimit))
              / root.volumeLimit

            Rectangle {
              anchors.left: parent.left
              width: Math.min(volumeTrack.fullWidth, volumeTrack.fillWidth)
              height: parent.height
              radius: parent.radius
              color: Commons.Color.accent
            }

            Rectangle {
              anchors.left: parent.left
              anchors.leftMargin: volumeTrack.fullWidth
              width: Math.max(0, volumeTrack.fillWidth - volumeTrack.fullWidth)
              height: parent.height
              radius: parent.radius
              color: Commons.Color.urgent
            }

            Rectangle {
              visible: root.volumeLimit > 100
              anchors.left: parent.left
              anchors.leftMargin: volumeTrack.fullWidth - width / 2
              anchors.verticalCenter: parent.verticalCenter
              width: Style.space(3)
              height: parent.height + Style.space(4)
              radius: width / 2
              color: root.foreground
              border.color: Commons.Color.popups.background
              border.width: 1
            }
          }

          Control {
            iconText: "+"
            verticalPadding: Style.space(2)
            tooltipText: strings.t("help.raiseVolume")
            enabled: root.volumePercent < root.volumeLimit
            onClicked: root.adjustVolume(5)
          }
        }

        GridLayout {
          Layout.fillWidth: true
          visible: !root.searchOpen
          columns: root.spotifySelected
            && playerActions.implicitWidth + columnSpacing
              + spotifyConnection.implicitWidth > width ? 1 : 2
          columnSpacing: Style.space(16)
          rowSpacing: Style.space(5)

          Row {
            id: playerActions
            spacing: Style.space(5)

            Control {
              enabled: !!root.systemOutput?.audio
              selected: root.systemOutput?.audio?.muted ?? false
              iconText: selected ? "󰝟" : "󰕾"
              text: "m"
              tooltipText: strings.t(selected ? "systemUnmute" : "systemMute")
              onClicked: root.toggleSystemMute()
            }
            Control {
              visible: root.canShuffle
              selected: root.player?.shuffle ?? false
              iconText: selected ? "󰒝" : "󰒞"
              text: "s"
              tooltipText: strings.t(selected ? "shuffleOn" : "shuffleOff")
              onClicked: root.toggleShuffle()
            }
            Control {
              visible: root.canRepeat
              readonly property bool track: root.player?.loopState === MprisLoopState.Track
              selected: track || root.player?.loopState === MprisLoopState.Playlist
              iconText: track ? "󰑘" : selected ? "󰑖" : "󰑗"
              text: "r"
              tooltipText: strings.t(track ? "repeatTrack"
                : selected ? "repeatPlaylist" : "repeatOff")
              onClicked: root.cycleRepeat()
            }
            Control {
              visible: root.spotifySelected && !root.spotifyNeedsSetup
              enabled: !!root.spotifyTrack && !root.spotifyTogglePending
                && !(spotifyLibrary.running && spotifyLibrary.action === "toggle")
                && !spotifyAuthorization.running
              dimmed: root.spotifyLiked === null
              selected: root.spotifyLiked === true
              iconText: selected ? "󰋑" : "󰋕"
              text: "a"
              tooltipText: strings.t(selected ? "spotifyLiked" : "spotifyLike")
              width: Math.max(implicitWidth, alternateLikeLabel.implicitWidth)
              onClicked: root.toggleSpotifyTrack()
            }
            Control {
              id: alternateLikeLabel
              visible: false
              iconText: root.spotifyLiked === true ? "󰋕" : "󰋑"
              text: "a"
            }
          }

          Item {
            id: spotifyConnection
            visible: root.spotifySelected
            Layout.fillWidth: true
            implicitWidth: spotifyConnectionButton.implicitWidth
            implicitHeight: spotifyConnectionButton.implicitHeight

            Control {
              id: spotifyConnectionButton
              anchors.right: parent.right
              width: Math.min(implicitWidth, parent.width)
              text: strings.t(root.spotifyConnected ? "spotifyReconnectButton"
                : "spotifySetupButton")
              onClicked: root.startSpotifySetup()
            }
          }
        }
      }

      Rectangle {
        parent: card.parent
        x: card.x
        y: card.y
        width: card.width
        height: card.height
        z: 1
        visible: !!root.playlistTrack
        color: "#80000000"
        LayoutMirroring.enabled: Commons.I18n.rightToLeft
        LayoutMirroring.childrenInherit: true

        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.AllButtons
        }

        Rectangle {
          anchors.fill: parent
          anchors.margins: Style.space(12)
          radius: Style.cornerRadius
          color: Commons.Color.popups.background
          border.color: Qt.alpha(root.foreground, 0.25)

          ColumnLayout {
            anchors.fill: parent
            anchors.margins: Style.spacing.popupPadding

            Label {
              Layout.fillWidth: true
              textFormat: Text.PlainText
              elide: Text.ElideRight
              font.bold: true
              text: strings.t("playlistTitle").arg(root.playlistTrackTitle)
            }

            Label {
              Layout.fillWidth: true
              wrapMode: Text.Wrap
              text: strings.t(root.playlistEntries.length
                ? "playlistControls" : "playlistLoading")
            }

            ListView {
              id: playlistList
              Layout.fillWidth: true
              Layout.fillHeight: true
              clip: true
              model: root.playlistEntries
              delegate: Rectangle {
                id: playlistRow
                required property var modelData
                width: ListView.view.width
                height: Style.space(32)
                color: ListView.isCurrentItem
                  ? Qt.alpha(root.foreground, 0.15) : "transparent"

                Label {
                  anchors.fill: parent
                  anchors.leftMargin: Style.space(8)
                  verticalAlignment: Text.AlignVCenter
                  elide: Text.ElideRight
                  textFormat: Text.PlainText
                  text: playlistRow.modelData.name
                }
              }
            }
          }
        }
      }

      Rectangle {
        parent: card.parent
        x: card.x
        y: card.y
        width: card.width
        height: card.height
        clip: true
        z: 1
        visible: root.hintsVisible
        color: "#80000000"
        LayoutMirroring.enabled: Commons.I18n.rightToLeft
        LayoutMirroring.childrenInherit: true

        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.AllButtons
          onWheel: wheel => { wheel.accepted = true }
        }

        Rectangle {
          anchors.centerIn: parent
          width: Math.min(Style.space(520),
            Math.max(0, parent.width - Style.space(24)))
          height: Math.min(Style.space(560),
            Math.max(0, parent.height - Style.space(24)))
          radius: Style.cornerRadius
          color: Commons.Color.popups.background
          border.color: Qt.alpha(root.foreground, 0.25)

          ColumnLayout {
            anchors.fill: parent
            anchors.margins: Style.spacing.popupPadding
            spacing: Style.space(10)

            Label {
              Layout.fillWidth: true
              font.pixelSize: Style.font.subtitle
              font.bold: true
              wrapMode: Text.Wrap
              text: strings.t("help.title")
            }

            Label {
              Layout.fillWidth: true
              wrapMode: Text.Wrap
              text: strings.t("help.popupControls")
            }

            Flickable {
              id: helpViewport
              Layout.fillWidth: true
              Layout.fillHeight: true
              clip: true
              contentWidth: width
              contentHeight: shortcutGuide.implicitHeight
              flickableDirection: Flickable.VerticalFlick
              boundsBehavior: Flickable.StopAtBounds
              QtControls.ScrollBar.vertical: QtControls.ScrollBar {
                policy: QtControls.ScrollBar.AsNeeded
                focusPolicy: Qt.NoFocus
              }

              ColumnLayout {
                id: shortcutGuide
                width: Math.max(0, helpViewport.width - Style.space(16))
                spacing: Style.space(12)

                Repeater {
                  model: [
                    ["help.playback", [
                      ["help.playPause", "Space / Enter"],
                      ["help.nextTrack", "j / n"],
                      ["help.previousTrack", "k / p"],
                      ["help.back", Commons.I18n.rightToLeft ? "l / →" : "h / ←", root.seekStep],
                      ["help.forward", Commons.I18n.rightToLeft ? "h / ←" : "l / →", root.seekStep],
                      ["help.back", Commons.I18n.rightToLeft ? "L" : "H", root.seekShiftStep],
                      ["help.forward", Commons.I18n.rightToLeft ? "H" : "L", root.seekShiftStep],
                      ["help.backOne", Commons.I18n.rightToLeft ? "<A-l>" : "<A-h>"],
                      ["help.forwardOne", Commons.I18n.rightToLeft ? "<A-h>" : "<A-l>"],
                      ["help.shuffle", "s"],
                      ["help.repeat", "r"]
                    ]],
                    ["help.volume", [
                      ["help.lowerVolume", "−"],
                      ["help.raiseVolume", "+ / ="],
                      ["help.mute", "m"]
                    ]],
                    ["help.navigation", [
                      ["help.nextPlayer", "J / ↓"],
                      ["help.previousPlayer", "K / ↑"],
                      ["help.focusApp", "o"],
                      ["help.nextPanel", "Tab"],
                      ["help.previousPanel", "Shift+Tab"],
                      ["help.close", "Esc"]
                    ]],
                    ["help.spotify", [
                      ["help.spotifyLike", "a"],
                      ["help.spotifyPlaylist", "A"],
                      ["help.spotifySearch", "f"],
                      ["help.spotifySetup", "S"]
                    ]]
                  ]

                  delegate: ColumnLayout {
                    id: helpSection
                    required property var modelData
                    Layout.fillWidth: true
                    visible: modelData[0] !== "help.spotify" || root.spotifySelected
                    spacing: Style.space(4)

                    Label {
                      Layout.fillWidth: true
                      font.bold: true
                      wrapMode: Text.Wrap
                      text: strings.t(helpSection.modelData[0])
                    }

                    Repeater {
                      model: helpSection.modelData[1]

                      delegate: Item {
                        id: shortcutRow
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: Math.max(actionLabel.height, keycap.height)

                        Label {
                          id: actionLabel
                          anchors.left: parent.left
                          width: Math.max(0, parent.width - keycap.width - Style.space(12))
                          wrapMode: Text.Wrap
                          text: shortcutRow.modelData.length === 3
                            ? strings.t(shortcutRow.modelData[0]).arg(
                              Commons.I18n.formatNumber(shortcutRow.modelData[2]))
                            : strings.t(shortcutRow.modelData[0])
                        }

                        Rectangle {
                          id: keycap
                          anchors.right: parent.right
                          width: Math.min(keyLabel.implicitWidth + Style.space(12),
                            parent.width * 0.45)
                          height: keyLabel.height + Style.space(4)
                          radius: Style.space(4)
                          color: Qt.alpha(root.foreground, 0.10)

                          Label {
                            id: keyLabel
                            anchors.centerIn: parent
                            width: Math.max(0, parent.width - Style.space(8))
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            font.bold: true
                            text: shortcutRow.modelData[1]
                          }
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }

      // Reveal feedback below the card without changing its size or focus.
      Item {
        id: noticeReveal
        readonly property real gap: Style.space(6)
        readonly property bool shown: root.opened && spotifyNoticeTimer.running
        property real reveal: shown ? 1 : 0
        Behavior on reveal {
          NumberAnimation {
            duration: Style.duration(noticeReveal.shown ? 180 : 120)
            easing.type: Easing.OutCubic
          }
        }

        width: shortcuts.width
        height: (noticeCard.height + gap) * reveal
        y: card.height - shortcuts.anchors.topMargin
        visible: height > 0
        clip: true

        BorderSurface {
          id: noticeCard
          width: parent.width
          height: noticeText.implicitHeight + contentTopInset + contentBottomInset
          y: parent.height - height
          padding: Style.space(8)
          radius: Style.cornerRadius
          color: Commons.Color.popups.background
          borderSpec: popup.borderSpec

          Label {
            id: noticeText
            x: noticeCard.contentLeftInset
            y: noticeCard.contentTopInset
            width: noticeCard.width - noticeCard.contentLeftInset - noticeCard.contentRightInset
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            text: root.spotifyNoticeKey ? strings.t(root.spotifyNoticeKey) : ""
          }
        }
      }
    }
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: root.foreground
    font.family: root.bar?.fontFamily ?? Style.font.family
    font.pixelSize: Style.font.bodySmall
  }

  component SeekControl: Control {
    required property int modelData
    required property int seconds
    readonly property bool pointsLeft: (seconds < 0) !== Commons.I18n.rightToLeft
    readonly property int magnitude: Math.abs(seconds)
    readonly property bool alt: magnitude === root.seekAltStep
    readonly property bool shifted: magnitude === root.seekShiftStep
    readonly property string key: pointsLeft ? "h" : "l"

    horizontalPadding: Style.space(4)
    iconText: (pointsLeft ? "◀" : "▶")
      .repeat(alt ? 2 : shifted ? 4 : 3)
    text: alt ? "<A-" + key + ">" : shifted ? key.toUpperCase() : key
    tooltipText: alt ? strings.t(seconds < 0 ? "help.backOne" : "help.forwardOne")
      : strings.t(seconds < 0 ? "help.back" : "help.forward")
        .arg(Commons.I18n.formatNumber(magnitude))
    Accessible.name: tooltipText + " (" + text + ")"
    enabled: root.canSeek
    onClicked: root.player.seek(seconds)
  }

  component Control: Button {
    property bool dimmed: false

    bordered: true
    foreground: root.foreground
    opacity: enabled && !dimmed ? 1 : 0.45
    Accessible.role: Accessible.Button
    Accessible.name: tooltipText || text
    Accessible.onPressAction: if (enabled) clicked()
  }
}
