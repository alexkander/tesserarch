import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
  id: sysmon

  required property var theme
  required property font font
  required property var compositor
  property bool open: false
  property var reading: null

  readonly property real warnAt: 0.6
  readonly property real critAt: 0.85
  readonly property real tempMin: 30
  readonly property real tempMax: 100
  readonly property real tempWarn: 70
  readonly property real tempCrit: 90
  readonly property real netMax: 125 * 1024 * 1024

  readonly property var memory: reading?.memory ?? null
  readonly property var sensors: reading?.sensors ?? null
  readonly property var gauges: {
    if (!reading) return []
    const memory = reading.memory
    const sensors = reading.sensors
    const list = [
      { key: "cpu", glyph: "\uf2db", level: reading.cpu, colour: levelColour(reading.cpu), tip: `CPU ${percent(reading.cpu)} · load ${reading.load.map(v => v.toFixed(2)).join(" ")}` },
      { key: "memory", glyph: "\uf538", level: memory.used / memory.total, colour: levelColour(memory.used / memory.total), tip: `Memory ${size(memory.used)} of ${size(memory.total)}` },
    ]
    if (sensors?.cpu) list.push({ key: "temp", glyph: "\uf2c9", level: (sensors.cpu - tempMin) / (tempMax - tempMin), colour: tempColour(sensors.cpu), tip: `CPU ${Math.round(sensors.cpu)} °C` })
    for (const disk of reading.disks) list.push({ key: "disk:" + disk.name, glyph: "\uf0a0", level: disk.used / disk.size, colour: levelColour(disk.used / disk.size), tip: `${disk.model || disk.name} · ${size(disk.used)} of ${size(disk.size)}` })
    const net = Math.max(reading.net.down, reading.net.up)
    list.push({ key: "net", glyph: "\uf0ec", level: rateLevel(net), colour: theme.accent, tip: `Network ↓ ${size(reading.net.down)}/s · ↑ ${size(reading.net.up)}/s` })
    return list
  }

  function toggle() {
    open = !open
  }

  function levelColour(level) {
    return level >= critAt ? theme.red : level >= warnAt ? theme.yellow : theme.foreground
  }

  function tempColour(degrees) {
    return degrees >= tempCrit ? theme.red : degrees >= tempWarn ? theme.yellow : theme.foreground
  }

  // Rates span bytes to gigabytes, so the gauge is logarithmic: a linear one would sit empty for any normal traffic.
  function rateLevel(rate) {
    return Math.log10(1 + rate) / Math.log10(1 + netMax)
  }

  function percent(level) {
    return Math.round(level * 100) + " %"
  }

  function size(value) {
    const units = ["B", "KB", "MB", "GB", "TB"]
    let unit = 0
    while (value >= 1024 && unit < units.length - 1) {
      value /= 1024
      unit++
    }
    return (unit === 0 ? Math.round(value) : value.toFixed(1)) + " " + units[unit]
  }

  IpcHandler {
    target: "sysmon"

    function toggle(): void {
      sysmon.toggle()
    }
  }

  Process {
    id: watcher
    running: true
    command: [Quickshell.env("HOME") + "/.local/bin/tess", "sysmon", "watch", "--interval", "2"]
    stdout: SplitParser {
      onRead: line => {
        try {
          sysmon.reading = JSON.parse(line)
        } catch (e) {
        }
      }
    }
    onExited: restart.start()
  }

  Timer {
    id: restart
    interval: 5000
    onTriggered: watcher.running = true
  }

  component Label: Text {
    color: sysmon.theme.foreground
    font.family: sysmon.font.family
    font.pixelSize: sysmon.font.pixelSize
    elide: Text.ElideRight
  }

  component Detail: Label {
    opacity: 0.6
    font.pixelSize: sysmon.font.pixelSize - 2
  }

  component Meter: Rectangle {
    property real level: 0
    property color fill: sysmon.theme.accent
    implicitHeight: 6
    radius: 3
    color: sysmon.theme.lighterBackground

    Rectangle {
      width: parent.width * Math.max(0, Math.min(1, parent.level))
      height: parent.height
      radius: parent.radius
      color: parent.fill
    }
  }

  component Heading: Label {
    Layout.topMargin: 10
    font.bold: true
  }

  component Reading: RowLayout {
    id: line
    property string name
    property string value
    property real level: -1
    property color fill: sysmon.theme.accent
    Layout.fillWidth: true
    spacing: 12

    Label {
      Layout.preferredWidth: 150
      opacity: 0.8
      text: line.name
    }

    Meter {
      visible: line.level >= 0
      Layout.fillWidth: true
      level: line.level
      fill: line.fill
    }

    Item {
      visible: line.level < 0
      Layout.fillWidth: true
    }

    Label {
      horizontalAlignment: Text.AlignRight
      text: line.value
    }
  }

  LazyLoader {
    active: sysmon.open

    PanelWindow {
      screen: Quickshell.screens.find(s => s.name === sysmon.compositor.focusedScreen) ?? null
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "sysmon"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      MouseArea {
        anchors.fill: parent
        onClicked: sysmon.open = false
      }

      Rectangle {
        anchors {
          right: parent.right
          bottom: parent.bottom
          rightMargin: 8
          bottomMargin: 34
        }
        width: 460
        height: Math.min(content.implicitHeight + 40, parent.height * 0.85)
        color: sysmon.theme.background
        border.color: sysmon.theme.accent
        border.width: 2
        radius: 10
        focus: true

        MouseArea {
          anchors.fill: parent
        }

        Keys.onEscapePressed: sysmon.toggle()
        Keys.onPressed: event => {
          if (event.key === Qt.Key_Down || event.key === Qt.Key_J) view.contentY = Math.min(view.contentY + 40, Math.max(0, view.contentHeight - view.height))
          else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) view.contentY = Math.max(0, view.contentY - 40)
          else return
          event.accepted = true
        }

        Flickable {
          id: view
          anchors {
            fill: parent
            margins: 20
          }
          contentHeight: content.implicitHeight
          clip: true
          boundsBehavior: Flickable.StopAtBounds

          ColumnLayout {
            id: content
            width: view.width
            spacing: 6

            Label {
              Layout.fillWidth: true
              font.bold: true
              text: "System monitor"
            }

            Label {
              visible: !sysmon.reading
              opacity: 0.6
              text: "Reading…"
            }

            Heading {
              visible: !!sysmon.reading
              text: "Processor"
            }

            Reading {
              visible: !!sysmon.reading
              name: "CPU"
              level: sysmon.reading?.cpu ?? 0
              fill: sysmon.levelColour(sysmon.reading?.cpu ?? 0)
              value: sysmon.percent(sysmon.reading?.cpu ?? 0)
            }

            Reading {
              visible: !!sysmon.reading
              name: `Load, ${sysmon.reading?.cores ?? "?"} threads`
              value: (sysmon.reading?.load ?? []).map(v => v.toFixed(2)).join(" · ")
            }

            Heading {
              visible: !!sysmon.memory
              text: "Memory"
            }

            Reading {
              visible: !!sysmon.memory
              name: "RAM"
              level: sysmon.memory ? sysmon.memory.used / sysmon.memory.total : 0
              fill: sysmon.levelColour(sysmon.memory ? sysmon.memory.used / sysmon.memory.total : 0)
              value: sysmon.memory ? `${sysmon.size(sysmon.memory.used)} / ${sysmon.size(sysmon.memory.total)}` : ""
            }

            Reading {
              visible: (sysmon.memory?.swap_total ?? 0) > 0
              name: "Swap"
              level: sysmon.memory?.swap_total ? sysmon.memory.swap_used / sysmon.memory.swap_total : 0
              value: sysmon.memory ? `${sysmon.size(sysmon.memory.swap_used)} / ${sysmon.size(sysmon.memory.swap_total)}` : ""
            }

            Heading {
              visible: !!sysmon.sensors
              text: "Temperatures and fans"
            }

            Reading {
              visible: !!sysmon.sensors?.cpu
              name: "CPU"
              level: sysmon.sensors?.cpu ? (sysmon.sensors.cpu - sysmon.tempMin) / (sysmon.tempMax - sysmon.tempMin) : 0
              fill: sysmon.tempColour(sysmon.sensors?.cpu ?? 0)
              value: Math.round(sysmon.sensors?.cpu ?? 0) + " °C"
            }

            Reading {
              visible: !!sysmon.sensors?.gpu
              name: "GPU"
              level: sysmon.sensors?.gpu ? (sysmon.sensors.gpu - sysmon.tempMin) / (sysmon.tempMax - sysmon.tempMin) : 0
              fill: sysmon.tempColour(sysmon.sensors?.gpu ?? 0)
              value: Math.round(sysmon.sensors?.gpu ?? 0) + " °C"
            }

            Repeater {
              model: sysmon.sensors?.nvme ?? []

              Reading {
                required property var modelData
                name: modelData.name
                level: (modelData.temp - sysmon.tempMin) / (sysmon.tempMax - sysmon.tempMin)
                fill: sysmon.tempColour(modelData.temp)
                value: Math.round(modelData.temp) + " °C"
              }
            }

            Repeater {
              model: sysmon.sensors?.fans ?? []

              Reading {
                required property var modelData
                name: modelData.name
                value: modelData.rpm ? modelData.rpm + " rpm" : "stopped"
              }
            }

            Heading {
              visible: (sysmon.reading?.disks ?? []).length > 0
              text: "Disks"
            }

            Repeater {
              model: sysmon.reading?.disks ?? []

              ColumnLayout {
                required property var modelData
                Layout.fillWidth: true
                spacing: 2

                Reading {
                  name: modelData.name
                  level: modelData.used / modelData.size
                  fill: sysmon.levelColour(modelData.used / modelData.size)
                  value: `${sysmon.size(modelData.used)} / ${sysmon.size(modelData.size)}`
                }

                Detail {
                  Layout.fillWidth: true
                  text: (modelData.model ? modelData.model + " · " : "") + modelData.mounts.join("  ")
                }
              }
            }

            Heading {
              visible: !!sysmon.reading
              text: "Throughput"
            }

            Reading {
              visible: !!sysmon.reading
              name: "Network ↓"
              level: sysmon.rateLevel(sysmon.reading?.net?.down ?? 0)
              value: sysmon.size(sysmon.reading?.net?.down ?? 0) + "/s"
            }

            Reading {
              visible: !!sysmon.reading
              name: "Network ↑"
              level: sysmon.rateLevel(sysmon.reading?.net?.up ?? 0)
              value: sysmon.size(sysmon.reading?.net?.up ?? 0) + "/s"
            }

            Reading {
              visible: !!sysmon.reading
              name: "Disk read"
              value: sysmon.size(sysmon.reading?.io?.read ?? 0) + "/s"
            }

            Reading {
              visible: !!sysmon.reading
              name: "Disk write"
              value: sysmon.size(sysmon.reading?.io?.write ?? 0) + "/s"
            }

            Detail {
              Layout.fillWidth: true
              Layout.topMargin: 10
              wrapMode: Text.Wrap
              text: "Updated every 2 s · ↑↓ scroll · Esc closes"
            }
          }
        }
      }
    }
  }
}
