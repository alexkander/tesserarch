import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
  id: sync

  required property var theme
  required property font font
  required property var compositor
  property bool open: false
  property var report: null
  property string failure: ""
  property var rates: ({})
  property var previous: ({})
  property int selected: 0

  readonly property string iconFont: "Font Awesome 7 Free"
  readonly property string command: Quickshell.env("HOME") + "/.local/bin/tess"
  property bool installed: true
  readonly property var folders: report?.folders ?? []
  readonly property var peers: report?.peers ?? []
  readonly property bool present: folders.length > 0 || peers.length > 0
  readonly property bool failing: folders.some(f => f.error || f.pullErrors > 0)
  readonly property bool busy: folders.some(f => moving(f))
  readonly property bool connected: peers.some(p => p.connected)

  function toggle() {
    open = !open
    if (open) {
      selected = 0
      refresh()
    }
  }

  function refresh() {
    if (!reader.running) reader.running = true
  }

  function move(step) {
    if (folders.length) selected = (selected + step + folders.length) % folders.length
  }

  function openFolder() {
    const folder = folders[selected]
    if (folder) Quickshell.execDetached(["xdg-open", folder.path])
  }

  function moving(folder) {
    return folder.needItems > 0 || !["idle", ""].includes(folder.state) || folder.sending.some(s => s.needItems > 0)
  }

  function size(bytes) {
    const units = ["B", "KB", "MB", "GB", "TB"]
    let value = bytes
    let unit = 0
    while (value >= 1000 && unit < units.length - 1) {
      value /= 1000
      unit++
    }
    return (unit ? value.toFixed(value < 10 ? 1 : 0) : value) + " " + units[unit]
  }

  function speed(bytes) {
    return bytes > 0 ? size(bytes) + "/s" : "—"
  }

  function mode(folder) {
    return { sendreceive: "both ways", receiveonly: "receive only", sendonly: "send only" }[folder.mode] ?? folder.mode
  }

  function headline(folder) {
    if (folder.paused) return "Paused"
    if (folder.error) return "Error: " + folder.error
    if (folder.pullErrors > 0) return `${folder.pullErrors} files could not be synced`
    const sending = folder.sending.filter(s => s.needItems > 0)
    const parts = []
    if (folder.needItems > 0) parts.push(`Downloading ${folder.needItems} items · ${size(folder.needBytes)} left`)
    for (const s of sending) parts.push(`Uploading to ${s.peer} · ${s.needItems} items · ${size(s.needBytes)}`)
    if (parts.length) return parts.join("\n")
    const states = {
      scanning: "Looking for changes", "scan-waiting": "Waiting to look for changes",
      "sync-waiting": "Waiting to sync", "sync-preparing": "Preparing to sync", syncing: "Syncing",
      cleaning: "Cleaning up", "clean-waiting": "Waiting to clean up"
    }
    return states[folder.state] ?? "Up to date"
  }

  function summary() {
    if (failure) return failure
    if (!present) return "Nothing set up: tess sync add"
    if (failing) return "Something could not be synced"
    if (busy) return "Syncing"
    return connected ? "Everything is in sync" : "In sync locally; no peer connected"
  }

  function measure(peers) {
    const now = Date.now() / 1000
    const next = {}
    const found = {}
    for (const peer of peers) {
      const before = previous[peer.id]
      next[peer.id] = { time: now, inBytes: peer.inBytes, outBytes: peer.outBytes }
      if (before && now > before.time && peer.connected) {
        found[peer.id] = {
          down: Math.max(0, (peer.inBytes - before.inBytes) / (now - before.time)),
          up: Math.max(0, (peer.outBytes - before.outBytes) / (now - before.time))
        }
      }
    }
    previous = next
    rates = found
  }

  IpcHandler {
    target: "sync"

    function toggle(): void {
      sync.toggle()
    }
  }

  Process {
    id: reader
    running: true
    command: [sync.command, "sync", "status"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const report = JSON.parse(text)
          sync.measure(report.peers)
          sync.report = report
          sync.failure = ""
          if (sync.selected >= sync.folders.length) sync.selected = 0
        } catch (e) {
          if (!text.trim()) return
          sync.failure = "Could not read Syncthing's state"
        }
      }
    }
    stderr: StdioCollector {
      // tess answers with its usage when the module that brings the command is not installed.
      onStreamFinished: {
        sync.installed = !text.startsWith("usage: tess ")
        if (text.trim() && sync.installed) sync.failure = text.trim().split("\n").pop().replace(/^tess sync: /, "")
      }
    }
  }

  Timer {
    interval: !sync.installed ? 300000 : sync.open ? 2000 : 15000
    running: true
    repeat: true
    onTriggered: sync.refresh()
  }

  component Glyph: Text {
    textFormat: Text.PlainText
    color: sync.theme.foreground
    font.family: sync.iconFont
    font.weight: Font.Black
    font.pixelSize: 12
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: sync.theme.foreground
    font.family: sync.font.family
    font.pixelSize: sync.font.pixelSize
    elide: Text.ElideRight
  }

  component Detail: Label {
    opacity: 0.6
    font.pixelSize: sync.font.pixelSize - 2
  }

  component Caption: Label {
    opacity: 0.6
    font.pixelSize: sync.font.pixelSize - 2
    font.capitalization: Font.AllUppercase
    font.letterSpacing: 1
  }

  LazyLoader {
    active: sync.open

    PanelWindow {
      id: window

      screen: Quickshell.screens.find(s => s.name === sync.compositor.focusedScreen) ?? null
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "sync"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      MouseArea {
        anchors.fill: parent
        onClicked: sync.open = false
      }

      Rectangle {
        anchors {
          right: parent.right
          bottom: parent.bottom
          rightMargin: 8
          bottomMargin: 34
        }
        width: 480
        height: content.implicitHeight + 40
        color: sync.theme.background
        border.color: sync.theme.accent
        border.width: 2
        radius: 10
        focus: true

        MouseArea {
          anchors.fill: parent
        }

        Keys.onEscapePressed: sync.toggle()
        Keys.onPressed: event => {
          if (event.key === Qt.Key_Down || event.key === Qt.Key_J || event.key === Qt.Key_Tab) sync.move(1)
          else if (event.key === Qt.Key_Up || event.key === Qt.Key_K || event.key === Qt.Key_Backtab) sync.move(-1)
          else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) sync.openFolder()
          else return
          event.accepted = true
        }

        ColumnLayout {
          id: content
          anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: 20
          }
          spacing: 6

          Label {
            Layout.fillWidth: true
            Layout.bottomMargin: 2
            font.bold: true
            text: "Synced folders"
          }

          Label {
            Layout.fillWidth: true
            Layout.bottomMargin: 6
            color: sync.failure || sync.failing ? sync.theme.red : sync.busy ? sync.theme.accent : sync.theme.foreground
            wrapMode: Text.Wrap
            text: sync.summary()
          }

          Caption {
            visible: sync.folders.length > 0
            text: "Folders"
          }

          Repeater {
            model: sync.folders

            Rectangle {
              id: row
              required property var modelData
              required property int index
              readonly property bool current: sync.selected === index
              readonly property var sending: modelData.sending.filter(s => s.files.length)

              Layout.fillWidth: true
              implicitHeight: lines.implicitHeight + 20
              radius: 6
              color: current ? sync.theme.lighterBackground : "transparent"

              ColumnLayout {
                id: lines
                anchors {
                  left: parent.left
                  right: parent.right
                  verticalCenter: parent.verticalCenter
                  leftMargin: 12
                  rightMargin: 12
                }
                spacing: 3

                RowLayout {
                  Layout.fillWidth: true
                  spacing: 10

                  Glyph {
                    color: row.modelData.error || row.modelData.pullErrors ? sync.theme.red
                      : sync.moving(row.modelData) ? sync.theme.accent : sync.theme.foreground
                    text: row.modelData.error || row.modelData.pullErrors ? "" : sync.moving(row.modelData) ? "" : ""

                    RotationAnimation on rotation {
                      running: sync.moving(row.modelData) && !row.modelData.error
                      from: 0
                      to: 360
                      duration: 1600
                      loops: Animation.Infinite
                    }
                  }

                  Label {
                    Layout.fillWidth: true
                    font.bold: true
                    text: row.modelData.label
                  }

                  Detail {
                    text: sync.size(row.modelData.globalBytes) + " · " + sync.mode(row.modelData)
                  }
                }

                Detail {
                  Layout.fillWidth: true
                  text: row.modelData.path + " · with " + (row.modelData.sending.map(s => s.peer).join(", ") || "nobody")
                }

                Label {
                  Layout.fillWidth: true
                  color: row.modelData.error || row.modelData.pullErrors ? sync.theme.red
                    : sync.moving(row.modelData) ? sync.theme.accent : sync.theme.foreground
                  font.pixelSize: sync.font.pixelSize - 1
                  wrapMode: Text.Wrap
                  text: sync.headline(row.modelData)
                }

                Repeater {
                  model: row.modelData.receiving.concat(row.modelData.queued).slice(0, 5)

                  Detail {
                    required property string modelData
                    required property int index
                    Layout.fillWidth: true
                    elide: Text.ElideMiddle
                    opacity: index < row.modelData.receiving.length ? 0.9 : 0.5
                    text: "↓ " + modelData
                  }
                }

                Repeater {
                  model: row.sending

                  ColumnLayout {
                    id: outgoing
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 1

                    Repeater {
                      model: outgoing.modelData.files

                      Detail {
                        required property string modelData
                        Layout.fillWidth: true
                        elide: Text.ElideMiddle
                        opacity: 0.9
                        text: "↑ " + modelData + "  → " + outgoing.modelData.peer
                      }
                    }
                  }
                }
              }

              MouseArea {
                cursorShape: Qt.PointingHandCursor
                anchors.fill: parent
                hoverEnabled: true
                onEntered: sync.selected = row.index
                onClicked: {
                  sync.selected = row.index
                  sync.openFolder()
                }
              }
            }
          }

          Caption {
            visible: sync.peers.length > 0
            Layout.topMargin: 8
            text: "Devices"
          }

          Repeater {
            model: sync.peers

            RowLayout {
              id: peer
              required property var modelData
              readonly property var rate: sync.rates[modelData.id]

              Layout.fillWidth: true
              Layout.leftMargin: 12
              Layout.rightMargin: 12
              spacing: 10

              Rectangle {
                width: 8
                height: 8
                radius: 4
                color: peer.modelData.connected ? sync.theme.accent : sync.theme.foreground
                opacity: peer.modelData.connected ? 1 : 0.4
              }

              ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Label {
                  Layout.fillWidth: true
                  text: peer.modelData.name
                }

                Detail {
                  Layout.fillWidth: true
                  text: peer.modelData.paused ? "Paused" : peer.modelData.connected ? "Connected · " + peer.modelData.address : "Not connected"
                }
              }

              Detail {
                visible: peer.modelData.connected
                opacity: peer.rate && (peer.rate.down > 0 || peer.rate.up > 0) ? 0.9 : 0.5
                text: "↓ " + sync.speed(peer.rate?.down ?? 0) + "   ↑ " + sync.speed(peer.rate?.up ?? 0)
              }
            }
          }

          Detail {
            Layout.fillWidth: true
            Layout.topMargin: 10
            wrapMode: Text.Wrap
            text: "↑↓ choose a folder · Enter opens it · Esc closes · tess sync adds folders and devices"
          }
        }
      }
    }
  }
}
