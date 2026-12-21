import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Wayland

Scope {
  id: bluetooth

  required property var theme
  required property font font
  required property var compositor
  property bool open: false

  readonly property string script: Quickshell.env("HOME") + "/.local/lib/tess/bluetooth"
  readonly property string iconFont: "Font Awesome 7 Free"
  readonly property string brandFont: "Font Awesome 7 Brands"

  readonly property var adapter: Bluetooth.defaultAdapter
  readonly property bool powered: adapter?.enabled ?? false
  readonly property var devices: adapter ? adapter.devices.values : []
  readonly property var connected: devices.filter(d => d.connected).sort(byName)
  readonly property var known: devices.filter(d => !d.connected && (d.paired || d.bonded)).sort(byName)
  readonly property var available: powered && adapter.discovering
    ? devices.filter(d => !d.connected && !d.paired && !d.bonded && d.deviceName).sort(byName) : []
  readonly property bool active: connected.length > 0

  readonly property var items: ["power", ...connected.concat(known, available).map(d => d.address)]
  property string selected: "power"
  property string pending: ""
  property string pendingText: ""
  property string message: ""
  property bool startedDiscovery: false

  function byName(a, b) {
    return a.name.localeCompare(b.name)
  }

  function toggle() {
    open = !open
    if (open) {
      message = ""
      selected = items[1] ?? "power"
    } else stopDiscovery()
  }

  function stopDiscovery() {
    if (startedDiscovery && adapter?.discovering) adapter.discovering = false
    startedDiscovery = false
  }

  function move(step) {
    const index = items.indexOf(selected)
    selected = items[index < 0 ? 0 : (index + step + items.length) % items.length]
  }

  function find(address) {
    return devices.find(d => d.address === address) ?? null
  }

  function run(args, label) {
    if (action.running) return
    message = ""
    pending = args[0] === "power" ? "power" : args[1]
    pendingText = label
    action.command = [script, ...args]
    action.running = true
  }

  function choose() {
    if (selected === "power") {
      run(["power", powered ? "off" : "on"], "")
      return
    }
    const device = find(selected)
    if (!device) return
    if (device.connected) run(["disconnect", device.address], "Disconnecting…")
    else if (device.paired || device.bonded) run(["connect", device.address], "Connecting…")
    else run(["pair", device.address], "Pairing…")
  }

  function forgetSelected() {
    const device = find(selected)
    if (!device || !(device.paired || device.bonded || device.trusted)) return
    const index = items.indexOf(selected)
    run(["forget", device.address], "Forgetting…")
    selected = items[index - 1] ?? "power"
  }

  function glyph(device) {
    const icon = device.icon ?? ""
    if (icon.startsWith("audio-headset") || icon.startsWith("audio-headphones")) return "\uf025"
    if (icon.startsWith("audio")) return "\uf028"
    if (icon === "input-mouse") return "\uf8cc"
    if (icon === "input-keyboard") return "\uf11c"
    if (icon === "input-gaming") return "\uf11b"
    if (icon === "phone") return "\uf3cd"
    if (icon === "computer") return "\uf109"
    if (icon.startsWith("video")) return "\uf26c"
    return "\uf1e6"
  }

  function detail(device) {
    if (pending === device.address && pendingText) return pendingText
    const battery = device.batteryAvailable ? ` · battery ${Math.round(device.battery * 100)}%` : ""
    if (device.connected) return `Connected${battery}`
    if (device.paired || device.bonded) return `Paired${battery}`
    return device.address
  }

  onItemsChanged: if (!items.includes(selected)) selected = items[1] ?? "power"

  IpcHandler {
    target: "bluetooth"

    function toggle(): void {
      bluetooth.toggle()
    }
  }

  Process {
    id: action
    onExited: {
      bluetooth.pending = ""
      bluetooth.pendingText = ""
    }
    stderr: StdioCollector {
      onStreamFinished: if (text.trim()) bluetooth.message = text.trim().split("\n").pop()
    }
  }

  Timer {
    interval: 5000
    running: bluetooth.open && bluetooth.powered && !(bluetooth.adapter?.discovering ?? true)
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      bluetooth.adapter.discovering = true
      bluetooth.startedDiscovery = true
    }
  }

  component Glyph: Text {
    textFormat: Text.PlainText
    color: bluetooth.theme.foreground
    font.family: bluetooth.iconFont
    font.weight: Font.Black
    font.pixelSize: 15
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: bluetooth.theme.foreground
    font.family: bluetooth.font.family
    font.pixelSize: bluetooth.font.pixelSize
    elide: Text.ElideRight
  }

  component Caption: Label {
    opacity: 0.6
    font.pixelSize: bluetooth.font.pixelSize - 2
    font.capitalization: Font.AllUppercase
    font.letterSpacing: 1
  }

  component DeviceRow: Rectangle {
    id: row
    required property var modelData
    readonly property var device: modelData
    readonly property bool current: bluetooth.selected === device.address

    Layout.fillWidth: true
    implicitHeight: 48
    radius: 6
    color: current ? bluetooth.theme.lighterBackground : "transparent"
    border.color: device.connected ? Qt.alpha(bluetooth.theme.accent, 0.5) : "transparent"
    border.width: 1

    Glyph {
      id: kind
      anchors {
        left: parent.left
        leftMargin: 12
        verticalCenter: parent.verticalCenter
      }
      width: 20
      horizontalAlignment: Text.AlignHCenter
      color: row.device.connected ? bluetooth.theme.accent : bluetooth.theme.foreground
      opacity: row.device.connected ? 1 : 0.6
      text: bluetooth.glyph(row.device)
    }

    Column {
      anchors {
        left: kind.right
        leftMargin: 12
        right: forget.left
        rightMargin: 8
        verticalCenter: parent.verticalCenter
      }

      Label {
        width: parent.width
        color: row.device.connected ? bluetooth.theme.accent : bluetooth.theme.foreground
        text: row.device.name
      }

      Label {
        width: parent.width
        opacity: 0.6
        font.pixelSize: bluetooth.font.pixelSize - 2
        text: bluetooth.detail(row.device) + (row.current && bluetooth.pending !== row.device.address
          ? (row.device.connected ? " · Enter to disconnect" : row.device.paired || row.device.bonded ? " · Enter to connect" : " · Enter to pair")
          : "")
      }
    }

    Glyph {
      id: forget
      anchors {
        right: parent.right
        rightMargin: 12
        verticalCenter: parent.verticalCenter
      }
      visible: row.current && (row.device.paired || row.device.bonded || row.device.trusted)
      opacity: forgetMouse.containsMouse ? 1 : 0.6
      font.pixelSize: 13
      text: "\uf2ed"

      MouseArea {
        id: forgetMouse
        cursorShape: Qt.PointingHandCursor
        anchors.fill: parent
        anchors.margins: -6
        hoverEnabled: true
        onClicked: bluetooth.forgetSelected()
      }
    }

    MouseArea {
      cursorShape: Qt.PointingHandCursor
      anchors.fill: parent
      hoverEnabled: true
      z: -1
      onEntered: bluetooth.selected = row.device.address
      onClicked: {
        bluetooth.selected = row.device.address
        bluetooth.choose()
      }
    }
  }

  LazyLoader {
    active: bluetooth.open

    PanelWindow {
      screen: Quickshell.screens.find(s => s.name === bluetooth.compositor.focusedScreen) ?? null
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "bluetooth"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      MouseArea {
        anchors.fill: parent
        onClicked: bluetooth.toggle()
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
        color: bluetooth.theme.background
        border.color: bluetooth.theme.accent
        border.width: 2
        radius: 10
        focus: true

        MouseArea {
          anchors.fill: parent
        }

        Keys.onEscapePressed: bluetooth.toggle()
        Keys.onPressed: event => {
          if (event.key === Qt.Key_Down || event.key === Qt.Key_J || event.key === Qt.Key_Tab) bluetooth.move(1)
          else if (event.key === Qt.Key_Up || event.key === Qt.Key_K || event.key === Qt.Key_Backtab) bluetooth.move(-1)
          else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) bluetooth.choose()
          else if (event.key === Qt.Key_Delete || event.key === Qt.Key_X) bluetooth.forgetSelected()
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
          spacing: 12

          Label {
            Layout.fillWidth: true
            font.bold: true
            text: "Bluetooth"
          }

          Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: -8
            Layout.rightMargin: -8
            implicitHeight: header.implicitHeight + 16
            radius: 6
            color: bluetooth.selected === "power" ? bluetooth.theme.lighterBackground : "transparent"

            MouseArea {
              anchors.fill: parent
              hoverEnabled: true
              onEntered: bluetooth.selected = "power"
            }

            RowLayout {
              id: header
              anchors {
                left: parent.left
                right: parent.right
                margins: 8
                verticalCenter: parent.verticalCenter
              }
              spacing: 12

              Text {
                textFormat: Text.PlainText
                color: bluetooth.powered ? bluetooth.theme.accent : bluetooth.theme.foreground
                opacity: bluetooth.powered ? 1 : 0.5
                font.family: bluetooth.brandFont
                font.pixelSize: 22
                text: "\uf294"
              }

              ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Label {
                  Layout.fillWidth: true
                  text: "Power"
                }

                Caption {
                  Layout.fillWidth: true
                  text: !bluetooth.adapter ? "No adapter" : !bluetooth.powered ? "Off" : bluetooth.adapter.discovering ? "On · searching" : "On"
                }
              }

              Rectangle {
                visible: !!bluetooth.adapter
                implicitWidth: 44
                implicitHeight: 24
                radius: 12
                color: bluetooth.powered ? bluetooth.theme.accent : bluetooth.theme.lighterBackground
                opacity: action.running && bluetooth.pending === "power" ? 0.5 : 1

                Rectangle {
                  x: bluetooth.powered ? parent.width - width - 3 : 3
                  anchors.verticalCenter: parent.verticalCenter
                  width: 18
                  height: 18
                  radius: 9
                  color: bluetooth.theme.background
                }

                MouseArea {
                  cursorShape: Qt.PointingHandCursor
                  anchors.fill: parent
                  onClicked: {
                    bluetooth.selected = "power"
                    bluetooth.choose()
                  }
                }
              }
            }
          }

          Caption {
            visible: bluetooth.connected.length > 0
            text: "Connected"
          }

          Repeater {
            model: bluetooth.connected
            DeviceRow {}
          }

          Caption {
            visible: bluetooth.known.length > 0
            text: "Paired"
          }

          Repeater {
            model: bluetooth.known
            DeviceRow {}
          }

          Caption {
            visible: bluetooth.powered
            text: "Available"
          }

          Label {
            visible: bluetooth.powered && bluetooth.available.length === 0
            Layout.fillWidth: true
            opacity: 0.5
            text: "Searching…"
          }

          Flickable {
            id: availableView
            visible: bluetooth.available.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(availableList.implicitHeight, 250)
            contentHeight: availableList.implicitHeight
            clip: true

            ColumnLayout {
              id: availableList
              width: parent.width
              spacing: 2

              Repeater {
                model: bluetooth.available

                DeviceRow {
                  onCurrentChanged: if (current) {
                    if (y < availableView.contentY) availableView.contentY = y
                    else if (y + height > availableView.contentY + availableView.height) availableView.contentY = y + height - availableView.height
                  }
                }
              }
            }
          }

          Label {
            visible: !!bluetooth.message
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: bluetooth.theme.red
            text: bluetooth.message
          }
        }
      }
    }
  }
}
