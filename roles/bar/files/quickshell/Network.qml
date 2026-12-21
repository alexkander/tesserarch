import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
  id: network

  required property var theme
  required property font font
  required property var compositor
  property bool open: false

  readonly property string script: Quickshell.env("HOME") + "/.local/lib/tess/network"
  readonly property string iconFont: "Font Awesome 7 Free"
  readonly property var dnsProviders: ["DHCP", "Cloudflare", "Google", "Custom"]

  property var info: ({})
  property var networks: []
  property real downloadRate: 0
  property real uploadRate: 0
  property real lastSample: 0
  property real lastRx: 0
  property real lastTx: 0
  property real ping: -1
  property real loss: -1
  property bool busy: false
  property string message: ""
  property string passwordSsid: ""
  property bool customDns: false
  property string qrImage: ""
  property string speedState: ""
  property var speed: ({})
  property string selected: ""
  signal refocus

  readonly property var known: networks.filter(n => n.known)
  readonly property var others: networks.filter(n => !n.known)
  readonly property string title: info.kind === "wifi" ? info.ssid : info.kind === "ethernet" ? "Ethernet" : "Disconnected"
  readonly property var items: {
    const list = []
    if (info.kind === "wifi") list.push("qr")
    if (info.kind) list.push("speed")
    if (info.hasWifi === true) list.push("wifi")
    for (const provider of dnsProviders) list.push("dns:" + provider)
    for (const net of known.concat(others)) list.push("net:" + net.ssid)
    return list
  }
  readonly property string firstNetwork: items.find(key => key.startsWith("net:")) ?? ""
  readonly property string subtitle: info.kind === "wifi" ? `${info.iface} · signal ${info.signal}%` : info.kind === "ethernet" ? info.iface : (info.wifi === false ? "Wi-Fi is off" : "No connection")

  function toggle() {
    if (open) {
      open = false
      return
    }
    message = ""
    passwordSsid = ""
    customDns = false
    qrImage = ""
    speedState = ""
    lastSample = 0
    ping = -1
    loss = -1
    selected = firstNetwork
    open = true
    scan.running = true
  }

  function bytes(value, suffix) {
    const units = ["B", "KB", "MB", "GB", "TB"]
    let i = 0
    while (value >= 1024 && i < units.length - 1) {
      value /= 1024
      i++
    }
    return `${value.toFixed(i === 0 ? 0 : 1)} ${units[i]}${suffix}`
  }

  function run(args, stdin) {
    if (busy) return
    busy = true
    message = ""
    action.input = stdin ?? ""
    action.stdinEnabled = stdin !== undefined
    action.command = [script, ...args]
    action.running = true
  }

  function choose(net) {
    if (net.inUse) run(["disconnect"])
    else if (net.known || !net.secured) run(["connect", net.ssid], "")
    else passwordSsid = passwordSsid === net.ssid ? "" : net.ssid
  }

  function move(step) {
    const count = items.length
    if (!count) return
    const index = items.indexOf(selected)
    selected = items[index < 0 ? 0 : (index + step + count) % count]
  }

  function activate() {
    const key = selected
    if (key === "qr") toggleQr()
    else if (key === "speed") startSpeedtest()
    else if (key === "wifi") run(["radio", info.wifi ? "off" : "on"])
    else if (key.startsWith("dns:")) setDns(key.slice(4))
    else if (key.startsWith("net:")) {
      const net = networks.find(n => n.ssid === key.slice(4))
      if (net) choose(net)
    }
  }

  function forgetSelected() {
    const net = networks.find(n => "net:" + n.ssid === selected)
    if (net && net.known && !net.inUse) run(["forget", net.ssid])
  }

  function toggleQr() {
    if (qrImage) qrImage = ""
    else qr.running = true
  }

  function startSpeedtest() {
    if (speedtest.running) return
    speedState = "running"
    speedtest.running = true
  }

  function setDns(provider) {
    if (provider === "Custom") customDns = !customDns
    else {
      customDns = false
      run(["dns", provider])
    }
  }

  IpcHandler {
    target: "network"

    function toggle(): void {
      network.toggle()
    }
  }

  Process {
    id: status
    command: [network.script, "status"]
    stdout: StdioCollector {
      onStreamFinished: {
        const info = JSON.parse(text)
        const now = Date.now()
        if (network.lastSample > 0 && info.iface === network.info.iface) {
          const seconds = (now - network.lastSample) / 1000
          network.downloadRate = Math.max(0, (info.rx - network.lastRx) / seconds)
          network.uploadRate = Math.max(0, (info.tx - network.lastTx) / seconds)
        } else {
          network.downloadRate = 0
          network.uploadRate = 0
        }
        network.lastSample = now
        network.lastRx = info.rx
        network.lastTx = info.tx
        network.info = info
      }
    }
  }

  Process {
    id: scan
    property bool rescan: true
    command: [network.script, "networks", rescan ? "yes" : "no"]
    onStarted: rescan = false
    stdout: StdioCollector {
      onStreamFinished: {
        network.networks = text.split("\n").filter(line => line).map(line => {
          const [inUse, signal, secured, known, ssid] = line.split("\t")
          return { inUse: inUse === "1", signal: Number(signal), secured: secured === "1", known: known === "1", ssid }
        }).sort((a, b) => b.inUse - a.inUse || b.signal - a.signal)
        if (!network.items.includes(network.selected)) network.selected = network.firstNetwork || network.items[0] || ""
      }
    }
  }

  Process {
    id: pinger
    command: [network.script, "ping"]
    stdout: StdioCollector {
      onStreamFinished: {
        const [ping, loss] = text.trim().split("\t").map(Number)
        network.ping = ping
        network.loss = loss
      }
    }
  }

  Process {
    id: action
    property string input: ""
    onStarted: {
      if (stdinEnabled) {
        write(input + "\n")
        stdinEnabled = false
      }
    }
    onExited: code => {
      network.busy = false
      if (code === 0) network.passwordSsid = ""
      status.running = true
      scan.running = true
    }
    stderr: StdioCollector {
      onStreamFinished: if (text.trim()) network.message = text.trim().split("\n").pop()
    }
  }

  Process {
    id: qr
    command: [network.script, "qr"]
    stdout: StdioCollector {
      onStreamFinished: if (text.trim()) network.qrImage = "file://" + text.trim() + "?" + Date.now()
    }
    stderr: StdioCollector {
      onStreamFinished: if (text.trim()) network.message = text.trim().split("\n").pop()
    }
  }

  Process {
    id: speedtest
    command: [network.script, "speedtest"]
    onExited: code => {
      if (code !== 0) network.speedState = "failed"
    }
    stdout: StdioCollector {
      onStreamFinished: {
        const [down, up, ping] = text.trim().split("\t")
        if (!up) return
        network.speed = { down, up, ping }
        network.speedState = "done"
      }
    }
  }

  Timer {
    interval: 1500
    running: network.open
    repeat: true
    triggeredOnStart: true
    onTriggered: if (!status.running) status.running = true
  }

  Timer {
    interval: 3000
    running: network.open
    repeat: true
    triggeredOnStart: true
    onTriggered: if (!pinger.running) pinger.running = true
  }

  Timer {
    interval: 10000
    running: network.open
    repeat: true
    onTriggered: if (!scan.running) {
      scan.rescan = true
      scan.running = true
    }
  }

  component Glyph: Text {
    textFormat: Text.PlainText
    color: network.theme.foreground
    font.family: network.iconFont
    font.weight: Font.Black
    font.pixelSize: 15
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: network.theme.foreground
    font.family: network.font.family
    font.pixelSize: network.font.pixelSize
    elide: Text.ElideRight
  }

  component Caption: Label {
    opacity: 0.6
    font.pixelSize: network.font.pixelSize - 2
    font.capitalization: Font.AllUppercase
    font.letterSpacing: 1
  }

  component Button: Rectangle {
    id: button
    property string glyph: ""
    property string text: ""
    property bool active: false
    property string key: ""
    readonly property bool current: !!key && network.selected === key
    signal clicked

    implicitWidth: glyph ? 34 : 90
    implicitHeight: 34
    radius: 6
    color: active ? network.theme.lighterBackground : current ? Qt.alpha(network.theme.lighterBackground, 0.6) : "transparent"
    border.color: current ? network.theme.accent : network.theme.lighterBackground
    border.width: current || !glyph ? 1 : 0

    Glyph {
      anchors.centerIn: parent
      visible: !!button.glyph
      text: button.glyph
    }

    Label {
      anchors.centerIn: parent
      visible: !!button.text
      text: button.text
      color: button.active ? network.theme.accent : network.theme.foreground
    }

    MouseArea {
      cursorShape: Qt.PointingHandCursor
      anchors.fill: parent
      hoverEnabled: true
      onEntered: if (button.key) network.selected = button.key
      onClicked: button.clicked()
    }
  }

  component Field: Rectangle {
    id: field
    property alias text: input.text
    property alias echoMode: input.echoMode
    property string placeholder: ""
    signal accepted
    signal cancelled

    Layout.fillWidth: true
    implicitHeight: 34
    radius: 6
    color: network.theme.lighterBackground
    onVisibleChanged: visible ? input.forceActiveFocus() : network.refocus()

    TextInput {
      id: input
      anchors {
        fill: parent
        leftMargin: 10
        rightMargin: 10
      }
      verticalAlignment: TextInput.AlignVCenter
      color: network.theme.foreground
      font: network.font
      Keys.onReturnPressed: field.accepted()
      Keys.onEnterPressed: field.accepted()
      Keys.onEscapePressed: field.cancelled()

      Label {
        anchors.verticalCenter: parent.verticalCenter
        visible: !input.text
        opacity: 0.5
        text: field.placeholder
      }
    }
  }

  component Stat: RowLayout {
    property string name
    property string value

    Layout.fillWidth: true
    Label {
      opacity: 0.7
      text: parent.name
    }
    Item {
      Layout.fillWidth: true
    }
    Label {
      text: parent.value
    }
  }

  component NetworkRow: ColumnLayout {
    id: row
    required property var modelData
    readonly property var net: modelData
    readonly property bool current: network.selected === "net:" + net.ssid

    Layout.fillWidth: true
    spacing: 4

    Rectangle {
      Layout.fillWidth: true
      implicitHeight: 44
      radius: 6
      color: row.current ? network.theme.lighterBackground : "transparent"
      border.color: row.net.inUse ? Qt.alpha(network.theme.accent, 0.5) : "transparent"
      border.width: 1

      Glyph {
        id: strength
        anchors {
          left: parent.left
          leftMargin: 12
          verticalCenter: parent.verticalCenter
        }
        opacity: 0.35 + 0.65 * row.net.signal / 100
        color: row.net.inUse ? network.theme.accent : network.theme.foreground
        text: "\uf1eb"
      }

      Column {
        anchors {
          left: strength.right
          leftMargin: 12
          right: icons.left
          rightMargin: 8
          verticalCenter: parent.verticalCenter
        }

        Label {
          width: parent.width
          color: row.net.inUse ? network.theme.accent : network.theme.foreground
          text: row.net.ssid
        }

        Label {
          width: parent.width
          opacity: 0.6
          font.pixelSize: network.font.pixelSize - 2
          text: row.net.inUse ? "Connected · Enter or click to disconnect" : row.net.known ? `Saved · ${row.net.signal}%${row.current ? " · Delete to forget" : ""}` : `${row.net.signal}%`
        }
      }

      Row {
        id: icons
        anchors {
          right: parent.right
          rightMargin: 12
          verticalCenter: parent.verticalCenter
        }
        spacing: 12

        Glyph {
          visible: row.net.known && !row.net.inUse && row.current
          opacity: forgetMouse.containsMouse ? 1 : 0.6
          text: "\uf2ed"

          MouseArea {
            cursorShape: Qt.PointingHandCursor
            id: forgetMouse
            anchors.fill: parent
            anchors.margins: -6
            hoverEnabled: true
            onClicked: network.run(["forget", row.net.ssid])
          }
        }

        Glyph {
          visible: row.net.secured
          opacity: 0.6
          font.pixelSize: 12
          text: "\uf023"
        }
      }

      MouseArea {
        cursorShape: Qt.PointingHandCursor
        anchors.fill: parent
        hoverEnabled: true
        z: -1
        onEntered: network.selected = "net:" + row.net.ssid
        onClicked: network.choose(row.net)
      }
    }

    Field {
      visible: network.passwordSsid === row.net.ssid
      echoMode: TextInput.Password
      placeholder: `Password for ${row.net.ssid}`
      onAccepted: network.run(["connect", row.net.ssid], text)
      onCancelled: network.passwordSsid = ""
    }
  }

  LazyLoader {
    active: network.open

    PanelWindow {
      screen: Quickshell.screens.find(s => s.name === network.compositor.focusedScreen) ?? null
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "network"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      MouseArea {
        anchors.fill: parent
        onClicked: network.open = false
      }

      Rectangle {
        id: panel
        anchors {
          right: parent.right
          bottom: parent.bottom
          rightMargin: 8
          bottomMargin: 34
        }
        width: 440
        height: content.implicitHeight + 40
        color: network.theme.background
        border.color: network.theme.accent
        border.width: 2
        radius: 10
        focus: true

        MouseArea {
          anchors.fill: parent
        }

        Keys.onEscapePressed: network.open = false
        Keys.onPressed: event => {
          if (event.key === Qt.Key_Down || event.key === Qt.Key_Right || event.key === Qt.Key_J || event.key === Qt.Key_L || event.key === Qt.Key_Tab) network.move(1)
          else if (event.key === Qt.Key_Up || event.key === Qt.Key_Left || event.key === Qt.Key_K || event.key === Qt.Key_H || event.key === Qt.Key_Backtab) network.move(-1)
          else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) network.activate()
          else if (event.key === Qt.Key_Delete) network.forgetSelected()
          else return
          event.accepted = true
        }

        Connections {
          target: network
          function onRefocus() {
            panel.forceActiveFocus()
          }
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
            text: "Network"
          }

          RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Glyph {
              font.pixelSize: 22
              color: network.info.kind ? network.theme.accent : network.theme.foreground
              opacity: network.info.kind ? 1 : 0.4
              text: network.info.kind === "ethernet" ? "\uf6ff" : "\uf1eb"
            }

            ColumnLayout {
              Layout.fillWidth: true
              spacing: 2

              Label {
                Layout.fillWidth: true
                font.bold: true
                text: network.title
              }

              Caption {
                Layout.fillWidth: true
                text: network.subtitle
              }
            }

            Button {
              visible: network.info.kind === "wifi"
              glyph: "\uf029"
              key: "qr"
              active: !!network.qrImage
              onClicked: network.toggleQr()
            }

            Button {
              visible: !!network.info.kind
              glyph: "\uf625"
              key: "speed"
              active: network.speedState !== ""
              onClicked: network.startSpeedtest()
            }

            Rectangle {
              visible: network.info.hasWifi === true
              implicitWidth: 44
              implicitHeight: 24
              radius: 12
              color: network.info.wifi ? network.theme.accent : network.theme.lighterBackground
              border.color: network.theme.foreground
              border.width: network.selected === "wifi" ? 2 : 0

              Rectangle {
                x: network.info.wifi ? parent.width - width - 3 : 3
                anchors.verticalCenter: parent.verticalCenter
                width: 18
                height: 18
                radius: 9
                color: network.theme.background
              }

              MouseArea {
                cursorShape: Qt.PointingHandCursor
                anchors.fill: parent
                hoverEnabled: true
                onEntered: network.selected = "wifi"
                onClicked: network.run(["radio", network.info.wifi ? "off" : "on"])
              }
            }
          }

          ColumnLayout {
            visible: !!network.qrImage
            Layout.fillWidth: true
            spacing: 8

            Image {
              Layout.alignment: Qt.AlignHCenter
              Layout.preferredWidth: 220
              Layout.preferredHeight: 220
              smooth: false
              source: network.qrImage
            }

            Caption {
              Layout.alignment: Qt.AlignHCenter
              text: `Scan to join ${network.info.ssid ?? ""}`
            }
          }

          Label {
            visible: network.speedState !== ""
            Layout.fillWidth: true
            text: network.speedState === "running" ? "Speed test: measuring…"
              : network.speedState === "failed" ? "Speed test failed"
              : `Speed test: ↓ ${network.speed.down} Mbps  ↑ ${network.speed.up} Mbps  · ${network.speed.ping} ms`
          }

          GridLayout {
            visible: !!network.info.kind
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 24
            rowSpacing: 6

            Stat {
              name: "Ping"
              value: network.ping >= 0 ? `${Math.round(network.ping)} ms` : "--"
            }
            Stat {
              name: "Packet loss"
              value: network.loss >= 0 ? `${network.loss}%` : "--"
            }
            Stat {
              name: "Receiving"
              value: network.bytes(network.downloadRate, "/s")
            }
            Stat {
              name: "Sending"
              value: network.bytes(network.uploadRate, "/s")
            }
            Stat {
              name: "Downloaded"
              value: network.bytes(network.info.rx ?? 0, "")
            }
            Stat {
              name: "Uploaded"
              value: network.bytes(network.info.tx ?? 0, "")
            }
            Stat {
              name: "IP address"
              value: network.info.ip || "--"
            }
            Stat {
              name: "Gateway"
              value: network.info.gateway || "--"
            }
          }

          Caption {
            text: "DNS provider"
          }

          RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Repeater {
              model: network.dnsProviders

              Button {
                required property string modelData
                Layout.fillWidth: true
                text: modelData
                key: "dns:" + modelData
                active: network.info.dns === modelData
                onClicked: network.setDns(modelData)
              }
            }
          }

          Field {
            visible: network.customDns
            placeholder: "DNS servers, e.g. 9.9.9.9 149.112.112.112"
            onAccepted: {
              network.customDns = false
              network.run(["dns", "Custom", text.trim()])
            }
            onCancelled: network.customDns = false
          }

          Caption {
            visible: network.known.length > 0
            text: "Known networks"
          }

          Repeater {
            model: network.known
            NetworkRow {}
          }

          Caption {
            visible: network.others.length > 0
            text: "Other networks"
          }

          Flickable {
            id: othersView
            visible: network.others.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(others.implicitHeight, 220)
            contentHeight: others.implicitHeight
            clip: true

            ColumnLayout {
              id: others
              width: parent.width
              spacing: 2

              Repeater {
                model: network.others
                NetworkRow {
                  onCurrentChanged: if (current) {
                    if (y < othersView.contentY) othersView.contentY = y
                    else if (y + height > othersView.contentY + othersView.height) othersView.contentY = y + height - othersView.height
                  }
                }
              }
            }
          }

          Label {
            visible: !!network.message || network.busy
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: network.busy ? network.theme.foreground : network.theme.red
            text: network.busy ? "Working…" : network.message
          }
        }
      }
    }
  }
}
