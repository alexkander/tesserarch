import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
  id: tunnels

  required property var theme
  required property font font
  required property var compositor
  property bool open: false

  readonly property string tess: Quickshell.env("HOME") + "/.local/bin/tess"
  readonly property string iconFont: "Font Awesome 7 Free"
  readonly property string home: Quickshell.env("HOME")

  property string tailnet: ""
  property string tailnetAddress: ""
  property string tailnetDetail: ""
  property var profiles: []
  property string vpnNote: ""
  property bool vpnInstalled: true
  property bool busy: false
  property string message: ""
  property int cursor: 0

  readonly property string connectedVpn: profiles.find(p => p.connected)?.name ?? ""
  readonly property bool active: tailnet === "connected" || connectedVpn !== ""
  readonly property bool present: tailnet === "connected" || tailnet === "disconnected" || profiles.length > 0
  readonly property bool tailnetInstalled: tailnet !== "absent"
  readonly property int first: tailnetInstalled ? 0 : 1

  function toggle(start) {
    open = !open
    if (open) {
      message = ""
      const connected = profiles.findIndex(p => p.connected)
      cursor = (start === "vpn" || !tailnetInstalled) && profiles.length ? (connected >= 0 ? connected : 0) + 1 : first
      refresh()
    }
  }

  function move(step) {
    const count = profiles.length + 1 - first
    if (count > 0) cursor = first + (cursor - first + step + count) % count
  }

  function activate() {
    if (cursor === 0) {
      if (tailnet === "connected" || tailnet === "disconnected") run(["tailnet", tailnet === "connected" ? "down" : "up"])
      return
    }
    const profile = profiles[cursor - 1]
    if (profile) run(profile.connected ? ["vpn", "disconnect"] : ["vpn", "connect", profile.name])
  }

  function refresh() {
    if (!tailnetStatus.running) tailnetStatus.running = true
    if (!vpnList.running) vpnList.running = true
  }

  function split(text) {
    const after = text.match(/^(.*?with:)\s*(.+)$/)
    if (after) return { prose: after[1], command: after[2] }
    const inside = text.match(/^(.*?)\s*\((sudo [^?)]+?)\s*\?\)\s*$/)
    if (inside) return { prose: inside[1], command: inside[2] }
    return { prose: text, command: "" }
  }

  function shortPath(path) {
    return path === home || path.startsWith(home + "/") ? "~" + path.slice(home.length) : path
  }

  function run(args) {
    if (busy) return
    busy = true
    message = ""
    action.command = [tess, ...args]
    action.running = true
  }

  IpcHandler {
    target: "tunnels"

    function vpn(): void {
      tunnels.toggle("vpn")
    }

    function tailnet(): void {
      tunnels.toggle("tailnet")
    }
  }

  Process {
    id: tailnetStatus
    command: [tunnels.tess, "tailnet", "status"]
    stdout: StdioCollector {
      onStreamFinished: {
        const line = text.trim()
        const state = line.startsWith("connected") ? "connected" : line.startsWith("not joined") ? "not joined" : line.startsWith("disconnected") ? "disconnected" : ""
        tunnels.tailnet = state
        tunnels.tailnetAddress = state === "connected" ? line.split(/\s+/)[1] : ""
        tunnels.tailnetDetail = state === "not joined" ? line.replace(/^not joined\s+/, "") : (line.match(/\((.*)\)/)?.[1] ?? "")
      }
    }
    stderr: StdioCollector {
      // tess answers with its usage when the module that brings the command is not installed.
      onStreamFinished: if (text.startsWith("usage: tess ")) {
        tunnels.tailnet = "absent"
        tunnels.tailnetDetail = ""
      } else if (text.trim()) {
        tunnels.tailnet = "unavailable"
        tunnels.tailnetDetail = text.trim().split("\n").pop().replace(/^tess tailnet: /, "")
      }
    }
  }

  Process {
    id: vpnList
    command: [tunnels.tess, "vpn", "list"]
    stdout: StdioCollector {
      onStreamFinished: {
        const lines = text.split("\n").filter(line => line.trim())
        if (lines.length === 1 && lines[0].startsWith("No VPN profiles")) {
          tunnels.profiles = []
          tunnels.vpnNote = lines[0]
          return
        }
        tunnels.vpnNote = ""
        tunnels.profiles = lines.map(line => {
          const [name, ...rest] = line.slice(2).trim().split(/\s+/)
          return { name, connected: line.startsWith("*"), saml: line.endsWith("(SAML)"), path: tunnels.shortPath(rest.join(" ").replace(/\s*\(SAML\)$/, "")) }
        })
      }
    }
    stderr: StdioCollector {
      onStreamFinished: tunnels.vpnInstalled = !text.startsWith("usage: tess ")
    }
  }

  Process {
    id: action
    onExited: {
      tunnels.busy = false
      tunnels.refresh()
    }
    stdout: StdioCollector {
      onStreamFinished: if (text.trim()) tunnels.message = text.trim().split("\n").pop()
    }
    stderr: StdioCollector {
      onStreamFinished: if (text.trim()) tunnels.message = text.trim().split("\n").pop().replace(/^tess (tailnet|vpn): /, "")
    }
  }

  Timer {
    interval: tunnels.tailnet === "absent" && !tunnels.vpnInstalled ? 300000 : tunnels.open ? 3000 : 15000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: tunnels.refresh()
  }

  component Glyph: Text {
    color: tunnels.theme.foreground
    font.family: tunnels.iconFont
    font.weight: Font.Black
    font.pixelSize: 15
  }

  component Label: Text {
    color: tunnels.theme.foreground
    font.family: tunnels.font.family
    font.pixelSize: tunnels.font.pixelSize
    elide: Text.ElideRight
  }

  component Caption: Label {
    opacity: 0.6
    font.pixelSize: tunnels.font.pixelSize - 2
    font.capitalization: Font.AllUppercase
    font.letterSpacing: 1
  }

  component CommandHint: ColumnLayout {
    id: hint
    property string text: ""
    readonly property var parts: tunnels.split(text)
    property bool copied: false

    Layout.fillWidth: true
    spacing: 6

    Label {
      Layout.fillWidth: true
      visible: !!hint.parts.prose
      wrapMode: Text.Wrap
      opacity: 0.6
      font.pixelSize: tunnels.font.pixelSize - 2
      text: hint.parts.prose
    }

    Rectangle {
      visible: !!hint.parts.command
      Layout.fillWidth: true
      implicitHeight: command.implicitHeight + 16
      radius: 6
      color: copyMouse.containsMouse ? tunnels.theme.lighterBackground : Qt.alpha(tunnels.theme.lighterBackground, 0.6)

      Label {
        id: command
        anchors {
          left: parent.left
          right: copyGlyph.left
          margins: 8
          verticalCenter: parent.verticalCenter
        }
        wrapMode: Text.WrapAnywhere
        elide: Text.ElideNone
        font.pixelSize: tunnels.font.pixelSize - 1
        text: hint.parts.command
      }

      Label {
        id: copyGlyph
        anchors {
          right: parent.right
          rightMargin: 10
          verticalCenter: parent.verticalCenter
        }
        color: hint.copied ? tunnels.theme.accent : tunnels.theme.foreground
        font.family: hint.copied ? tunnels.font.family : tunnels.iconFont
        font.weight: hint.copied ? Font.Normal : Font.Black
        font.pixelSize: tunnels.font.pixelSize - 1
        text: hint.copied ? "Copied" : "\uf0c5"
      }

      MouseArea {
        id: copyMouse
        cursorShape: Qt.PointingHandCursor
        anchors.fill: parent
        hoverEnabled: true
        onClicked: {
          Quickshell.clipboardText = hint.parts.command
          hint.copied = true
          copiedTimer.restart()
        }
      }

      Timer {
        id: copiedTimer
        interval: 1500
        onTriggered: hint.copied = false
      }
    }
  }

  component Switch: Rectangle {
    id: toggle
    property bool on: false
    signal clicked

    implicitWidth: 44
    implicitHeight: 24
    radius: 12
    color: on ? tunnels.theme.accent : tunnels.theme.lighterBackground
    opacity: tunnels.busy ? 0.5 : 1

    Rectangle {
      x: toggle.on ? parent.width - width - 3 : 3
      anchors.verticalCenter: parent.verticalCenter
      width: 18
      height: 18
      radius: 9
      color: tunnels.theme.background
    }

    MouseArea {
      cursorShape: Qt.PointingHandCursor
      anchors.fill: parent
      onClicked: toggle.clicked()
    }
  }

  LazyLoader {
    active: tunnels.open

    PanelWindow {
      id: window

      screen: Quickshell.screens.find(s => s.name === tunnels.compositor.focusedScreen) ?? null
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "tunnels"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      MouseArea {
        anchors.fill: parent
        onClicked: tunnels.open = false
      }

      Rectangle {
        anchors {
          right: parent.right
          bottom: parent.bottom
          rightMargin: 8
          bottomMargin: 34
        }
        width: 420
        height: content.implicitHeight + 40
        color: tunnels.theme.background
        border.color: tunnels.theme.accent
        border.width: 2
        radius: 10
        focus: true

        MouseArea {
          anchors.fill: parent
        }

        Keys.onEscapePressed: tunnels.open = false
        Keys.onPressed: event => {
          if (event.key === Qt.Key_Down || event.key === Qt.Key_J || event.key === Qt.Key_Tab) tunnels.move(1)
          else if (event.key === Qt.Key_Up || event.key === Qt.Key_K || event.key === Qt.Key_Backtab) tunnels.move(-1)
          else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) tunnels.activate()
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
          spacing: 14

          Label {
            Layout.fillWidth: true
            font.bold: true
            text: tunnels.tailnetInstalled && tunnels.vpnInstalled ? "Tailnet and VPN" : tunnels.tailnetInstalled ? "Tailnet" : "VPN"
          }

          Caption {
            Layout.fillWidth: true
            visible: tunnels.tailnetInstalled && tunnels.vpnInstalled
            text: "Tailnet"
          }

          Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: -8
            Layout.rightMargin: -8
            visible: tunnels.tailnetInstalled
            implicitHeight: tailnetRow.implicitHeight + 16
            radius: 6
            color: tunnels.cursor === 0 ? tunnels.theme.lighterBackground : "transparent"

            MouseArea {
              anchors.fill: parent
              hoverEnabled: true
              onEntered: tunnels.cursor = 0
            }

            RowLayout {
              id: tailnetRow
              anchors {
                left: parent.left
                right: parent.right
                margins: 8
                verticalCenter: parent.verticalCenter
              }
              spacing: 12

              Glyph {
                font.pixelSize: 20
                color: tunnels.tailnet === "connected" ? tunnels.theme.accent : tunnels.theme.foreground
                opacity: tunnels.tailnet === "connected" ? 1 : 0.5
                text: ""
              }

              ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Label {
                  Layout.fillWidth: true
                  font.bold: true
                  text: tunnels.tailnet === "connected" ? `Connected · ${tunnels.tailnetAddress}`
                    : tunnels.tailnet === "disconnected" ? "Disconnected"
                    : tunnels.tailnet === "not joined" ? "Not joined"
                    : tunnels.tailnet === "unavailable" ? "Unavailable" : "…"
                }

                CommandHint {
                  visible: !!tunnels.tailnetDetail
                  text: tunnels.tailnetDetail
                }
              }

              Switch {
                visible: tunnels.tailnet === "connected" || tunnels.tailnet === "disconnected"
                on: tunnels.tailnet === "connected"
                onClicked: tunnels.run(["tailnet", on ? "down" : "up"])
              }
            }
          }

          Rectangle {
            Layout.fillWidth: true
            visible: tunnels.tailnetInstalled && tunnels.vpnInstalled
            implicitHeight: 1
            color: tunnels.theme.lighterBackground
          }

          Caption {
            Layout.fillWidth: true
            visible: tunnels.tailnetInstalled && tunnels.vpnInstalled
            text: "VPN"
          }

          CommandHint {
            visible: tunnels.vpnInstalled && !!tunnels.vpnNote
            text: tunnels.vpnNote
          }

          Repeater {
            model: tunnels.profiles

            Rectangle {
              id: row
              required property var modelData
              required property int index

              Layout.fillWidth: true
              implicitHeight: 48
              radius: 6
              color: tunnels.cursor === index + 1 ? tunnels.theme.lighterBackground : "transparent"
              border.color: modelData.connected ? Qt.alpha(tunnels.theme.accent, 0.5) : "transparent"
              border.width: 1

              Glyph {
                id: shield
                anchors {
                  left: parent.left
                  leftMargin: 12
                  verticalCenter: parent.verticalCenter
                }
                color: row.modelData.connected ? tunnels.theme.accent : tunnels.theme.foreground
                opacity: row.modelData.connected ? 1 : 0.6
                text: ""
              }

              Column {
                anchors {
                  left: shield.right
                  leftMargin: 12
                  right: parent.right
                  rightMargin: 12
                  verticalCenter: parent.verticalCenter
                }

                Label {
                  width: parent.width
                  color: row.modelData.connected ? tunnels.theme.accent : tunnels.theme.foreground
                  text: row.modelData.name + (row.modelData.saml ? "  · SAML" : "")
                }

                Label {
                  width: parent.width
                  opacity: 0.6
                  font.pixelSize: tunnels.font.pixelSize - 2
                  elide: Text.ElideMiddle
                  text: row.modelData.connected ? "Connected · Enter or click to disconnect" : row.modelData.path
                }
              }

              MouseArea {
                id: rowMouse
                cursorShape: Qt.PointingHandCursor
                anchors.fill: parent
                hoverEnabled: true
                onEntered: tunnels.cursor = row.index + 1
                onClicked: tunnels.run(row.modelData.connected ? ["vpn", "disconnect"] : ["vpn", "connect", row.modelData.name])
              }
            }
          }

          Label {
            visible: tunnels.busy
            Layout.fillWidth: true
            opacity: 0.7
            text: "Working…"
          }

          CommandHint {
            visible: !!tunnels.message && !tunnels.busy
            text: tunnels.message
          }
        }
      }
    }
  }
}
