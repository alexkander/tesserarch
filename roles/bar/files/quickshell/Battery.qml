import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Wayland

Scope {
  id: battery

  required property var theme
  required property font font
  required property var compositor
  property bool open: false

  readonly property string iconFont: "Font Awesome 7 Free"
  readonly property string command: Quickshell.env("HOME") + "/.local/bin/tess"

  readonly property var device: UPower.displayDevice
  readonly property var cells: UPower.devices.values.filter(d => d.isLaptopBattery && d.isPresent)
  readonly property bool present: cells.length > 0
  readonly property real level: device?.percentage ?? 0
  readonly property int state: device?.state ?? UPowerDeviceState.Unknown
  readonly property bool charging: state === UPowerDeviceState.Charging
  readonly property bool plugged: !UPower.onBattery
  readonly property bool low: !plugged && level <= 0.15

  property bool profilesAvailable: false
  readonly property var profiles: !profilesAvailable ? [] : [
    { key: "profile:saver", value: PowerProfile.PowerSaver, name: "Power saver", detail: "Quieter and cooler, longer on battery" },
    { key: "profile:balanced", value: PowerProfile.Balanced, name: "Balanced", detail: "The default" },
    ...(PowerProfiles.hasPerformanceProfile
      ? [{ key: "profile:performance", value: PowerProfile.Performance, name: "Performance", detail: "Fastest, louder fans" }] : [])
  ]

  property string limitBattery: ""
  property int limitStart: 0
  property int limitStop: 100
  readonly property bool limitSupported: limitBattery !== ""
  readonly property bool limited: limitSupported && limitStop < 100
  property string message: ""

  readonly property var items: [...(present ? ["range"] : []), ...profiles.map(p => p.key), ...(limitSupported ? ["limit"] : [])]
  property string selected: ""

  readonly property var ranges: [
    { seconds: 3600, name: "last hour" },
    { seconds: 6 * 3600, name: "last 6 hours" },
    { seconds: 24 * 3600, name: "last 24 hours" },
    { seconds: 7 * 24 * 3600, name: "last 7 days" }
  ]
  property int range: 1
  property var chargeHistory: []
  property var rateHistory: []

  function toggle() {
    open = !open
    if (open) {
      message = ""
      refresh()
      loadHistory()
      selected = profiles.find(p => p.value === PowerProfiles.profile)?.key ?? items[0] ?? ""
    }
  }

  function refresh() {
    if (!reader.running) reader.running = true
  }

  function window(points, start) {
    const known = points.filter(p => p.state !== 0)
    const before = known.filter(p => p.time < start).pop()
    return [...(before ? [{ time: start, value: before.value, state: before.state }] : []), ...known.filter(p => p.time >= start)]
  }

  function shiftRange(step) {
    range = (range + step + ranges.length) % ranges.length
    loadHistory()
  }

  function loadHistory() {
    const cell = cells[0]
    if (!cell || history.running) return
    const path = "/org/freedesktop/UPower/devices/battery_" + cell.nativePath.split("/").pop()
    const span = String(ranges[range].seconds)
    history.command = ["sh", "-c",
      "for kind in charge rate; do busctl --system --json=short call org.freedesktop.UPower \"$1\" org.freedesktop.UPower.Device GetHistory suu $kind \"$2\" 200 || echo null; done",
      "sh", path, span]
    history.running = true
  }

  function move(step) {
    if (!items.length) return
    const index = items.indexOf(selected)
    selected = items[index < 0 ? 0 : (index + step + items.length) % items.length]
  }

  function choose() {
    if (selected === "range") {
      shiftRange(1)
      return
    }
    const profile = profiles.find(p => p.key === selected)
    if (profile) PowerProfiles.profile = profile.value
    else if (selected === "limit" && !action.running) {
      message = ""
      action.command = [command, "battery", limited ? "full" : "limit"]
      action.running = true
    }
  }

  function duration(seconds) {
    const minutes = Math.round(seconds / 60)
    if (minutes < 60) return `${minutes} min`
    return `${Math.floor(minutes / 60)} h ${String(minutes % 60).padStart(2, "0")} min`
  }

  function summary() {
    if (!present) return "No battery"
    if (charging) return device.timeToFull > 0 ? `Charging · full in ${duration(device.timeToFull)}` : "Charging"
    if (state === UPowerDeviceState.FullyCharged) return "Fully charged"
    if (plugged) return limited ? `Not charging · held below ${limitStop} %` : "Plugged in, not charging"
    return device.timeToEmpty > 0 ? `On battery · ${duration(device.timeToEmpty)} left` : "On battery"
  }

  function glyph() {
    if (!present) return "\uf1e6"
    if (level > 0.85) return "\uf240"
    if (level > 0.6) return "\uf241"
    if (level > 0.35) return "\uf242"
    if (level > 0.1) return "\uf243"
    return "\uf244"
  }

  onItemsChanged: if (!items.includes(selected)) selected = items[0] ?? ""

  IpcHandler {
    target: "battery"

    function toggle(): void {
      battery.toggle()
    }
  }

  Process {
    id: reader
    running: true
    command: ["sh", "-c", "for b in /sys/class/power_supply/BAT*; do [ -e \"$b/charge_control_end_threshold\" ] && [ -x /usr/local/bin/battery-charge-limit ] && echo \"${b##*/} $(cat \"$b/charge_control_start_threshold\" 2>/dev/null || echo 0) $(cat \"$b/charge_control_end_threshold\")\" && exit; done; true"]
    stdout: StdioCollector {
      onStreamFinished: {
        const fields = text.trim().split(" ")
        battery.limitBattery = fields.length === 3 ? fields[0] : ""
        battery.limitStart = fields.length === 3 ? Number(fields[1]) : 0
        battery.limitStop = fields.length === 3 ? Number(fields[2]) : 100
      }
    }
  }

  Process {
    running: true
    command: ["test", "-x", "/usr/bin/powerprofilesctl"]
    onExited: code => battery.profilesAvailable = code === 0
  }

  Process {
    id: history
    stdout: StdioCollector {
      onStreamFinished: {
        const parse = line => {
          try {
            return JSON.parse(line).data[0].map(([time, value, state]) => ({ time, value, state })).sort((a, b) => a.time - b.time)
          } catch (e) {
            return []
          }
        }
        const lines = text.trim().split("\n")
        battery.chargeHistory = parse(lines[0] ?? "")
        battery.rateHistory = parse(lines[1] ?? "")
      }
    }
  }

  Timer {
    interval: 60000
    running: battery.open
    repeat: true
    onTriggered: battery.loadHistory()
  }

  Process {
    id: cycles
    property var counts: ({})
    running: battery.open
    command: ["sh", "-c", "for b in /sys/class/power_supply/BAT*; do echo \"${b##*/} $(cat \"$b/cycle_count\" 2>/dev/null || echo -)\"; done"]
    stdout: StdioCollector {
      onStreamFinished: {
        const counts = {}
        for (const line of text.trim().split("\n")) {
          const [name, count] = line.split(" ")
          if (name) counts[name] = count
        }
        cycles.counts = counts
      }
    }
  }

  Process {
    id: action
    onExited: battery.refresh()
    stderr: StdioCollector {
      onStreamFinished: if (text.trim()) battery.message = text.trim().split("\n").pop()
    }
  }

  component Glyph: Text {
    color: battery.theme.foreground
    font.family: battery.iconFont
    font.weight: Font.Black
    font.pixelSize: 15
  }

  component Label: Text {
    color: battery.theme.foreground
    font.family: battery.font.family
    font.pixelSize: battery.font.pixelSize
    elide: Text.ElideRight
  }

  component Detail: Label {
    opacity: 0.6
    font.pixelSize: battery.font.pixelSize - 2
  }

  component Caption: Label {
    opacity: 0.6
    font.pixelSize: battery.font.pixelSize - 2
    font.capitalization: Font.AllUppercase
    font.letterSpacing: 1
  }

  component ChoiceRow: Rectangle {
    id: row
    required property string key
    required property string title
    required property string detail
    required property bool active
    property bool toggle: false
    readonly property bool current: battery.selected === key

    Layout.fillWidth: true
    implicitHeight: 48
    radius: 6
    color: current ? battery.theme.lighterBackground : "transparent"
    border.color: active && !toggle ? Qt.alpha(battery.theme.accent, 0.5) : "transparent"
    border.width: 1

    Column {
      anchors {
        left: parent.left
        leftMargin: 12
        right: indicator.left
        rightMargin: 8
        verticalCenter: parent.verticalCenter
      }

      Label {
        width: parent.width
        color: row.active && !row.toggle ? battery.theme.accent : battery.theme.foreground
        text: row.title
      }

      Detail {
        width: parent.width
        text: row.detail
      }
    }

    Item {
      id: indicator
      anchors {
        right: parent.right
        rightMargin: 12
        verticalCenter: parent.verticalCenter
      }
      width: row.toggle ? 44 : 16
      height: 24

      Glyph {
        visible: !row.toggle && row.active
        anchors.centerIn: parent
        font.pixelSize: 12
        color: battery.theme.accent
        text: "\uf00c"
      }

      Rectangle {
        visible: row.toggle
        anchors.fill: parent
        radius: 12
        color: row.active ? battery.theme.accent : battery.theme.background
        opacity: action.running ? 0.5 : 1

        Rectangle {
          x: row.active ? parent.width - width - 3 : 3
          anchors.verticalCenter: parent.verticalCenter
          width: 18
          height: 18
          radius: 9
          color: row.active ? battery.theme.background : battery.theme.foreground
        }
      }
    }

    MouseArea {
      cursorShape: Qt.PointingHandCursor
      anchors.fill: parent
      hoverEnabled: true
      onEntered: battery.selected = row.key
      onClicked: {
        battery.selected = row.key
        battery.choose()
      }
    }
  }

  LazyLoader {
    active: battery.open

    PanelWindow {
      screen: Quickshell.screens.find(s => s.name === battery.compositor.focusedScreen) ?? null
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "battery"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      MouseArea {
        anchors.fill: parent
        onClicked: battery.open = false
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
        color: battery.theme.background
        border.color: battery.theme.accent
        border.width: 2
        radius: 10
        focus: true

        MouseArea {
          anchors.fill: parent
        }

        Keys.onEscapePressed: battery.toggle()
        Keys.onPressed: event => {
          if (battery.selected === "range" && (event.key === Qt.Key_Right || event.key === Qt.Key_L)) battery.shiftRange(1)
          else if (battery.selected === "range" && (event.key === Qt.Key_Left || event.key === Qt.Key_H)) battery.shiftRange(-1)
          else if (event.key === Qt.Key_Down || event.key === Qt.Key_J || event.key === Qt.Key_Tab) battery.move(1)
          else if (event.key === Qt.Key_Up || event.key === Qt.Key_K || event.key === Qt.Key_Backtab) battery.move(-1)
          else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) battery.choose()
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
            Layout.bottomMargin: 6
            font.bold: true
            text: "Battery"
          }

          RowLayout {
            Layout.fillWidth: true
            spacing: 14

            Glyph {
              font.pixelSize: 30
              color: battery.low ? battery.theme.red : battery.charging ? battery.theme.accent : battery.theme.foreground
              text: battery.glyph()
            }

            ColumnLayout {
              Layout.fillWidth: true
              spacing: 2

              Label {
                visible: battery.present
                font.pixelSize: battery.font.pixelSize + 8
                font.bold: true
                text: Math.round(battery.level * 100) + " %"
              }

              Detail {
                Layout.fillWidth: true
                text: battery.summary()
              }

              Detail {
                visible: battery.present && Math.abs(battery.device?.changeRate ?? 0) > 0.05
                Layout.fillWidth: true
                text: `${battery.charging ? "Charging at" : "Drawing"} ${Math.abs(battery.device?.changeRate ?? 0).toFixed(1)} W`
              }
            }
          }

          Caption {
            visible: battery.present
            Layout.topMargin: 8
            text: "Health"
          }

          Repeater {
            model: battery.cells

            Detail {
              required property var modelData
              Layout.fillWidth: true
              opacity: 0.8
              wrapMode: Text.Wrap
              text: {
                const name = modelData.nativePath.split("/").pop()
                const health = modelData.healthSupported ? `${Math.round(modelData.healthPercentage)} % of its design capacity` : "capacity unknown"
                const count = cycles.counts[name]
                return (battery.cells.length > 1 ? `${name}: ${Math.round(modelData.percentage * 100)} % · ` : "") + health
                  + (count && count !== "-" ? ` · ${count} cycles` : "")
              }
            }
          }

          Rectangle {
            id: rangeRow
            visible: battery.present
            Layout.fillWidth: true
            Layout.topMargin: 8
            Layout.leftMargin: -8
            Layout.rightMargin: -8
            implicitHeight: 30
            radius: 6
            color: battery.selected === "range" ? battery.theme.lighterBackground : "transparent"

            Caption {
              anchors {
                left: parent.left
                leftMargin: 8
                verticalCenter: parent.verticalCenter
              }
              text: "History"
            }

            Detail {
              anchors {
                right: parent.right
                rightMargin: 8
                verticalCenter: parent.verticalCenter
              }
              opacity: battery.selected === "range" ? 1 : 0.6
              text: (battery.selected === "range" ? "\u2039 " : "") + battery.ranges[battery.range].name + (battery.selected === "range" ? " \u203a" : "")
            }

            MouseArea {
              cursorShape: Qt.PointingHandCursor
              anchors.fill: parent
              hoverEnabled: true
              onEntered: battery.selected = "range"
              onClicked: {
                battery.selected = "range"
                battery.shiftRange(1)
              }
            }
          }

          Item {
            visible: battery.present
            Layout.fillWidth: true
            implicitHeight: 120

            readonly property real end: Date.now() / 1000
            readonly property real start: end - battery.ranges[battery.range].seconds
            readonly property var charge: battery.window(battery.chargeHistory, start)
            readonly property var rate: battery.window(battery.rateHistory, start)
            readonly property real topRate: Math.max(5, Math.ceil(Math.max(0, ...rate.map(p => p.value)) / 5) * 5)
            readonly property bool empty: charge.length === 0

            onChargeChanged: plot.requestPaint()
            onRateChanged: plot.requestPaint()

            Canvas {
              id: plot
              anchors {
                fill: parent
                rightMargin: 34
                bottomMargin: 16
              }

              onPaint: {
                const ctx = getContext("2d")
                const area = parent
                ctx.reset()
                const x = t => (t - area.start) / (area.end - area.start) * width
                ctx.strokeStyle = Qt.alpha(battery.theme.foreground, 0.12)
                ctx.lineWidth = 1
                for (const fraction of [0, 0.5, 1]) {
                  ctx.beginPath()
                  ctx.moveTo(0, Math.round(fraction * (height - 1)) + 0.5)
                  ctx.lineTo(width, Math.round(fraction * (height - 1)) + 0.5)
                  ctx.stroke()
                }
                const series = (points, top) => {
                  const path = points.map(p => [x(p.time), height - p.value / top * height])
                  if (path.length) path.push([width, path[path.length - 1][1]])
                  return path
                }
                const level = series(area.charge, 100)
                if (level.length > 1) {
                  ctx.beginPath()
                  ctx.moveTo(level[0][0], height)
                  for (const [px, py] of level) ctx.lineTo(px, py)
                  ctx.lineTo(width, height)
                  ctx.closePath()
                  ctx.fillStyle = Qt.alpha(battery.theme.accent, 0.18)
                  ctx.fill()
                  ctx.beginPath()
                  level.forEach(([px, py], i) => i ? ctx.lineTo(px, py) : ctx.moveTo(px, py))
                  ctx.strokeStyle = battery.theme.accent
                  ctx.lineWidth = 2
                  ctx.stroke()
                }
                const power = series(area.rate, area.topRate)
                if (power.length > 1) {
                  ctx.beginPath()
                  power.forEach(([px, py], i) => i ? ctx.lineTo(px, py) : ctx.moveTo(px, py))
                  ctx.strokeStyle = battery.theme.red
                  ctx.lineWidth = 1.5
                  ctx.stroke()
                }
              }
            }

            Detail {
              anchors {
                left: plot.right
                leftMargin: 6
                top: plot.top
                topMargin: -6
              }
              color: battery.theme.red
              opacity: 0.9
              text: parent.topRate + " W"
            }

            Detail {
              anchors {
                left: plot.right
                leftMargin: 6
                bottom: plot.bottom
                bottomMargin: -6
              }
              text: "0"
            }

            Detail {
              anchors {
                left: plot.left
                top: plot.bottom
                topMargin: 2
              }
              text: battery.ranges[battery.range].name.replace("last ", "") + " ago"
            }

            Detail {
              anchors {
                right: plot.right
                top: plot.bottom
                topMargin: 2
              }
              text: "now"
            }

            Detail {
              visible: parent.empty
              anchors.centerIn: plot
              width: plot.width - 20
              horizontalAlignment: Text.AlignHCenter
              wrapMode: Text.Wrap
              text: "Nothing recorded yet: UPower records while the battery charges or discharges"
            }
          }

          Detail {
            visible: battery.present
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            textFormat: Text.StyledText
            text: `<font color="${battery.theme.accent}">\u25a0</font> charge level &nbsp; <font color="${battery.theme.red}">\u25a0</font> charge or discharge rate`
          }

          Caption {
            visible: battery.profiles.length > 0
            Layout.topMargin: 8
            text: "Power profile"
          }

          Repeater {
            model: battery.profiles

            ChoiceRow {
              required property var modelData
              key: modelData.key
              title: modelData.name
              detail: modelData.detail
              active: PowerProfiles.profile === modelData.value
            }
          }

          Detail {
            visible: battery.profilesAvailable && PowerProfiles.degradationReason !== PerformanceDegradationReason.None
            Layout.fillWidth: true
            color: battery.theme.red
            opacity: 1
            wrapMode: Text.Wrap
            text: "Performance is held back: " + PerformanceDegradationReason.toString(PowerProfiles.degradationReason)
          }

          Caption {
            visible: battery.limitSupported
            Layout.topMargin: 8
            text: "Charge limit"
          }

          ChoiceRow {
            visible: battery.limitSupported
            key: "limit"
            toggle: true
            title: battery.limited ? `Kept between ${battery.limitStart} and ${battery.limitStop} %` : "Charging to 100 %"
            detail: battery.limited ? "Enter charges to 100 % until the next boot" : "Until the next boot; Enter limits it again"
            active: battery.limited
          }

          Label {
            visible: !!battery.message
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: battery.theme.red
            text: battery.message
          }
        }
      }
    }
  }
}
