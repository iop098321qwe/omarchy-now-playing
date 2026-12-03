import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Panel {
  id: root
  moduleName: "grymm.now-playing"

  readonly property var media: bar?.shell?.firstPartyServiceFor("omarchy.media") ?? null
  readonly property var players: Mpris.players.values
  property string selectedPlayer: ""
  property bool hintsVisible: false
  readonly property var player: players.find(p => p.dbusName === selectedPlayer)
    ?? media?.activePlayer ?? players.find(p => p.isPlaying) ?? players[0] ?? null
  readonly property color foreground: bar?.foreground ?? Commons.Color.foreground
  readonly property bool playing: !!player?.isPlaying
  readonly property string title: player?.trackTitle.slice(0, 256) ?? ""
  readonly property real length: player?.lengthSupported ? Math.max(0, player.length) : 0
  readonly property bool canSeek: !!player?.canSeek
  readonly property bool canToggle: !!player && (player.canTogglePlaying
    || (playing ? player.canPause : player.canPlay))
  readonly property bool canVolume: !!player?.volumeSupported && !!player?.canControl
  readonly property bool canShuffle: !!player?.shuffleSupported && !!player?.canControl
  readonly property bool canRepeat: !!player?.loopSupported && !!player?.canControl

  // Quickshell projects Position from its last update. Read it periodically
  // while this panel is visible so progress advances between MPRIS signals.
  readonly property real position: readPosition(clock.tick)
  function readPosition(tick) {
    return player?.positionSupported ? Math.max(0, player.position) : 0
  }

  implicitHeight: bar?.barSize ?? Style.bar.sizeHorizontal
  implicitWidth: bar?.vertical ? implicitHeight : barRow.implicitWidth + Style.space(16)

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  onPlayersChanged: {
    if (!players.some(p => p.dbusName === selectedPlayer)) selectedPlayer = ""
  }

  // Keep controls on the same player when pausing changes the shell's
  // automatically selected source. Follow the active source between opens.
  onOpenedChanged: {
    selectedPlayer = opened ? (player?.dbusName ?? "") : ""
    if (!opened) hintsVisible = false
  }

  function cyclePlayer(delta) {
    if (players.length < 2) return
    const index = players.indexOf(player)
    selectedPlayer = players[(index + delta + players.length) % players.length].dbusName
  }

  function transport(action) {
    if (!player) return
    switch (action) {
      case "previous": if (player.canGoPrevious) player.previous(); break
      case "next": if (player.canGoNext) player.next(); break
      case "playPause":
        if (playing && player.canPause) player.pause()
        else if (!playing && player.canPlay) player.play()
        else if (player.canTogglePlaying) player.togglePlaying()
        break
    }
  }

  function time(seconds) {
    const whole = Math.floor(seconds)
    const remainder = whole % 60
    return Commons.I18n.formatNumber(Math.floor(whole / 60)) + ":"
      + (remainder < 10 ? Commons.I18n.formatNumber(0) : "")
      + Commons.I18n.formatNumber(remainder)
  }

  function adjustVolume(delta) {
    if (canVolume) player.volume = Math.max(0, Math.min(1, player.volume + delta))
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
    Label {
      color: root.barForeground
      text: root.playing ? "󰏤" : "󰝚"
    }
    Label {
      visible: !root.bar?.vertical && text !== ""
      width: Math.min(implicitWidth, Style.space(145))
      elide: Text.ElideRight
      color: root.barForeground
      text: root.title
    }
  }

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: root.toggle()
  }

  KeyboardPanel {
    id: popup
    anchorItem: root
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: shortcuts
    contentWidth: popup.fittedContentWidth(Style.space(410))
    contentHeight: popup.fittedContentHeight(content.implicitHeight)

    PanelKeyCatcher {
      id: keyboard
      anchors.fill: parent
      onCloseRequested: root.close()
      onActivateRequested: if (root.canToggle) root.transport("playPause")
      onMoveRequested: function(dx, dy) {
        if (dy) root.cyclePlayer(dy)
        else if (root.canSeek) root.player.seek(dx * 5)
      }
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(key, modifiers) {
        if (modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return
        switch (key) {
          case "p": root.transport("previous"); break
          case "n": root.transport("next"); break
          case "-": root.adjustVolume(-0.05); break
          case "=":
          case "+": root.adjustVolume(0.05); break
          case "s": root.toggleShuffle(); break
          case "r": root.cycleRepeat(); break
        }
      }

      // Catch shifted keys before the shared handler interprets h/j/k/l.
      Item {
        id: shortcuts
        Keys.onPressed: function(event) {
          event.accepted = false
          const modifiers = event.modifiers & (Qt.ShiftModifier | Qt.ControlModifier
            | Qt.AltModifier | Qt.MetaModifier)
          if (event.text === "?" && (modifiers === Qt.NoModifier || modifiers === Qt.ShiftModifier)) {
            if (!event.isAutoRepeat) root.hintsVisible = !root.hintsVisible
            event.accepted = true
            return
          }
          if (modifiers === Qt.NoModifier && (event.key === Qt.Key_J || event.key === Qt.Key_K)) {
            if (!event.isAutoRepeat) root.transport(event.key === Qt.Key_J ? "next" : "previous")
            event.accepted = true
            return
          }
          if (modifiers !== Qt.ShiftModifier) return
          switch (event.key) {
            case Qt.Key_H: if (root.canSeek) root.player.seek(-15); break
            case Qt.Key_L: if (root.canSeek) root.player.seek(15); break
            case Qt.Key_J: root.cyclePlayer(1); break
            case Qt.Key_K: root.cyclePlayer(-1); break
            default: return
          }
          event.accepted = true
        }
      }

      ColumnLayout {
        id: content
        width: parent.width
        spacing: Style.space(8)

        Label {
          Layout.fillWidth: true
          font.pixelSize: Style.font.subtitle
          font.bold: true
          elide: Text.ElideRight
          text: root.title || strings.t(root.player ? "untitled" : "empty")
        }

        Label {
          Layout.fillWidth: true
          visible: text !== ""
          elide: Text.ElideRight
          text: root.player?.trackArtist.slice(0, 256) ?? ""
        }

        Label {
          Layout.fillWidth: true
          visible: text !== ""
          elide: Text.ElideRight
          text: root.player?.trackAlbum.slice(0, 256) ?? ""
        }

        RowLayout {
          Layout.fillWidth: true
          visible: !!root.player
          Label {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: root.player ? strings.t("player")
              .arg(Commons.I18n.formatNumber(root.players.indexOf(root.player) + 1))
              .arg(Commons.I18n.formatNumber(root.players.length))
              .arg(root.player.identity.slice(0, 128)) : ""
          }
          Control {
            visible: root.players.length > 1
            text: "↑"
            onClicked: root.cyclePlayer(-1)
          }
          Control {
            visible: root.players.length > 1
            text: "↓"
            onClicked: root.cyclePlayer(1)
          }
        }

        Label {
          visible: !!root.player
          text: strings.t(root.playing ? "playing"
            : root.player?.playbackState === MprisPlaybackState.Paused ? "paused" : "stopped")
        }

        Rectangle {
          Layout.fillWidth: true
          implicitHeight: Style.space(8)
          visible: root.length > 0 && !!root.player?.positionSupported
          radius: height / 2
          color: Qt.alpha(root.foreground, 0.2)

          Rectangle {
            width: root.length > 0 ? parent.width * Math.min(1, root.position / root.length) : 0
            height: parent.height
            radius: parent.radius
            color: Commons.Color.accent
          }

          MouseArea {
            anchors.fill: parent
            enabled: root.canSeek
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => { root.player.position = root.length * mouse.x / width }
          }
        }

        Label {
          visible: !!root.player?.positionSupported
          text: root.length > 0 ? strings.t("time").arg(root.time(root.position)).arg(root.time(root.length))
            : root.time(root.position)
        }

        Flow {
          Layout.fillWidth: true
          spacing: Style.space(5)
          visible: !!root.player

          Control {
            text: strings.t("previous")
            enabled: !!root.player?.canGoPrevious
            onClicked: root.transport("previous")
          }
          Control {
            text: strings.t(root.playing ? "pause" : "play")
            enabled: root.canToggle
            onClicked: root.transport("playPause")
          }
          Control {
            text: strings.t("next")
            enabled: !!root.player?.canGoNext
            onClicked: root.transport("next")
          }
          Control {
            visible: root.canShuffle
            text: strings.t(root.player?.shuffle ? "shuffleOn" : "shuffleOff")
            onClicked: root.toggleShuffle()
          }
          Control {
            visible: root.canRepeat
            text: strings.t(root.player?.loopState === MprisLoopState.Track ? "repeatTrack"
              : root.player?.loopState === MprisLoopState.Playlist ? "repeatPlaylist" : "repeatOff")
            onClicked: root.cycleRepeat()
          }
          Control {
            visible: root.canVolume
            text: "−"
            enabled: root.player?.volume > 0
            onClicked: root.adjustVolume(-0.05)
          }
          Control {
            visible: root.canVolume
            text: "+"
            enabled: root.player?.volume < 1
            onClicked: root.adjustVolume(0.05)
          }
        }

        Label {
          visible: root.canVolume
          text: root.canVolume ? strings.t("volume")
            .arg(Commons.I18n.formatNumber(Math.round(root.player.volume * 100))) : ""
        }

        Label {
          Layout.fillWidth: true
          visible: root.hintsVisible
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
          text: strings.t("keys")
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

  component Control: Button {
    foreground: root.foreground
    opacity: enabled ? 1 : 0.45
  }
}
