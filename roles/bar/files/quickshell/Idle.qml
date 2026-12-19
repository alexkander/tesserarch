import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
  id: idle

  required property var theme
  required property font font
  required property var compositor
  property bool open: false
  property bool awake: false
  property var minutes: ({ screensaver: 5, lock: 10, suspend: 30 })
  property var night: ({ on: false, start: "20:00", end: "07:00", temperature: 4000 })
  property string selected: "awake"
  property string message: ""

  readonly property string iconFont: "Font Awesome 7 Free"
  readonly property string command: Quickshell.env("HOME") + "/.local/bin/tess"
  readonly property var choices: [0, 1, 2, 3, 5, 10, 15, 20, 30, 45, 60, 90, 120, 180, 240]
  readonly property var steps: [
    { key: "screensaver", name: "Screensaver", detail: "The wallpaper and the clock; the first key or move ends it" },
    { key: "lock", name: "Lock", detail: "Your password brings the session back" },
    { key: "suspend", name: "Suspend", detail: "Locked first, as when the lid closes" }
  ]
  readonly property var warmths: [2500, 3000, 3500, 4000, 4500, 5000, 5500, 6000]
  readonly property var nightRows: [
    { key: "start", name: "Starts", detail: "The screen turns warm" },
    { key: "end", name: "Ends", detail: "Back to normal colours" },
    { key: "temperature", name: "Warmth", detail: "Lower is warmer" }
  ]
  readonly property var items: ["awake", ...steps.map(step => step.key), "night", ...nightRows.map(row => "night." + row.key)]

  function toggle() {
    open = !open
    if (open) {
      selected = "awake"
      message = ""
      if (!reader.running) reader.running = true
      if (!nightReader.running) nightReader.running = true
    }
  }

  function save(args) {
    writer.queue = writer.queue.concat([[command, ...args]])
    if (!writer.running) writer.flush()
  }

  function warmth(kelvin) {
    return kelvin <= 3000 ? `${kelvin} K · very warm` : kelvin <= 4000 ? `${kelvin} K · warm` : `${kelvin} K · slightly warm`
  }

  function later(time, step) {
    const [hours, mins] = time.split(":").map(Number)
    const total = (Math.round((hours * 60 + mins) / 30) * 30 + step * 30 + 1440) % 1440
    return String(Math.floor(total / 60)).padStart(2, "0") + ":" + String(total % 60).padStart(2, "0")
  }

  function shiftNight(key, step) {
    let next
    if (key === "temperature") {
      const index = warmths.findIndex(value => value >= night.temperature)
      next = warmths[Math.min(warmths.length - 1, Math.max(0, (index < 0 ? warmths.length - 1 : index) + step))]
      if (next === night.temperature) return
    } else {
      const other = key === "start" ? night.end : night.start
      next = later(night[key], step)
      if (next === other) next = later(next, step)
    }
    night = Object.assign({}, night, { [key]: next })
    save(["night", "set", key, String(next)])
  }

  function toggleNight() {
    night = Object.assign({}, night, { on: !night.on })
    save(["night", night.on ? "on" : "off"])
  }

  function move(step) {
    const index = items.indexOf(selected)
    selected = items[(index + step + items.length) % items.length]
  }

  function duration(value) {
    if (!value) return "Never"
    if (value < 60) return `After ${value} min`
    const hours = Math.floor(value / 60)
    return `After ${hours} h` + (value % 60 ? ` ${value % 60} min` : "")
  }

  function shift(key, step) {
    const current = minutes[key] ?? 0
    let index = choices.indexOf(current)
    if (index < 0) {
      const above = choices.findIndex(value => value > current)
      index = above < 0 ? choices.length : above - (step > 0 ? 1 : 0)
    }
    const next = choices[Math.min(choices.length - 1, Math.max(0, index + step))]
    if (next === current) return
    minutes = Object.assign({}, minutes, { [key]: next })
    save(["idle", "set", key, String(next)])
  }

  function adjust(step) {
    if (selected.startsWith("night.")) shiftNight(selected.slice(6), step)
    else if (steps.some(row => row.key === selected)) shift(selected, step)
    else return false
    return true
  }

  function choose() {
    if (selected === "awake") awake = !awake
    else if (selected === "night") toggleNight()
    else adjust(1)
  }

  IpcHandler {
    target: "idle"

    function toggle(): void {
      idle.toggle()
    }

    function awake(): void {
      idle.awake = !idle.awake
    }
  }

  Process {
    id: inhibitor
    running: idle.awake
    stdinEnabled: true
    command: ["systemd-inhibit", "--what=idle", "--who=Stay awake", "--why=Turned on from the bar", "--mode=block", "cat"]
    onExited: code => {
      if (idle.awake && code !== 0) {
        idle.awake = false
        idle.message = "Could not hold the machine awake"
      }
    }
  }

  Process {
    id: reader
    running: true
    command: [idle.command, "idle", "status"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          idle.minutes = JSON.parse(text)
        } catch (e) {
          idle.message = "tess idle is not installed here"
        }
      }
    }
  }

  Process {
    id: nightReader
    running: true
    command: [idle.command, "night", "status"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          idle.night = JSON.parse(text)
        } catch (e) {
          idle.message = "tess night is not installed here"
        }
      }
    }
  }

  Process {
    id: writer
    property var queue: []

    function flush() {
      if (!queue.length) return
      command = queue[0]
      queue = queue.slice(1)
      running = true
    }

    onExited: code => {
      if (code !== 0) idle.message = "Could not save the change"
      flush()
    }
  }

  component Glyph: Text {
    color: idle.theme.foreground
    font.family: idle.iconFont
    font.weight: Font.Black
    font.pixelSize: 15
  }

  component Label: Text {
    color: idle.theme.foreground
    font.family: idle.font.family
    font.pixelSize: idle.font.pixelSize
    elide: Text.ElideRight
  }

  component Detail: Label {
    opacity: 0.6
    font.pixelSize: idle.font.pixelSize - 2
  }

  component Caption: Label {
    opacity: 0.6
    font.pixelSize: idle.font.pixelSize - 2
    font.capitalization: Font.AllUppercase
    font.letterSpacing: 1
  }

  LazyLoader {
    active: idle.open

    PanelWindow {
      screen: Quickshell.screens.find(s => s.name === idle.compositor.focusedScreen) ?? null
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "idle"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      MouseArea {
        anchors.fill: parent
        onClicked: idle.open = false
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
        color: idle.theme.background
        border.color: idle.theme.accent
        border.width: 2
        radius: 10
        focus: true

        MouseArea {
          anchors.fill: parent
        }

        Keys.onEscapePressed: idle.toggle()
        Keys.onPressed: event => {
          if ((event.key === Qt.Key_Right || event.key === Qt.Key_L) && idle.adjust(1)) {}
          else if ((event.key === Qt.Key_Left || event.key === Qt.Key_H) && idle.adjust(-1)) {}
          else if (event.key === Qt.Key_Down || event.key === Qt.Key_J || event.key === Qt.Key_Tab) idle.move(1)
          else if (event.key === Qt.Key_Up || event.key === Qt.Key_K || event.key === Qt.Key_Backtab) idle.move(-1)
          else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) idle.choose()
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
            text: "Idle and night light"
          }

          Rectangle {
            Layout.fillWidth: true
            implicitHeight: 56
            radius: 6
            color: idle.selected === "awake" ? idle.theme.lighterBackground : "transparent"

            Glyph {
              id: mug
              anchors {
                left: parent.left
                leftMargin: 12
                verticalCenter: parent.verticalCenter
              }
              font.pixelSize: 20
              color: idle.awake ? idle.theme.accent : idle.theme.foreground
              opacity: idle.awake ? 1 : 0.6
              text: "\uf0f4"
            }

            Column {
              anchors {
                left: mug.right
                leftMargin: 14
                right: toggle.left
                rightMargin: 8
                verticalCenter: parent.verticalCenter
              }

              Label {
                width: parent.width
                color: idle.awake ? idle.theme.accent : idle.theme.foreground
                text: "Stay awake"
              }

              Detail {
                width: parent.width
                text: idle.awake ? "On until you turn it off or log out: nothing below runs" : "Off: the steps below run when the machine sits idle"
              }
            }

            Rectangle {
              id: toggle
              anchors {
                right: parent.right
                rightMargin: 12
                verticalCenter: parent.verticalCenter
              }
              width: 44
              height: 24
              radius: 12
              color: idle.awake ? idle.theme.accent : idle.theme.background

              Rectangle {
                x: idle.awake ? parent.width - width - 3 : 3
                anchors.verticalCenter: parent.verticalCenter
                width: 18
                height: 18
                radius: 9
                color: idle.awake ? idle.theme.background : idle.theme.foreground
              }
            }

            MouseArea {
              cursorShape: Qt.PointingHandCursor
              anchors.fill: parent
              hoverEnabled: true
              onEntered: idle.selected = "awake"
              onClicked: {
                idle.selected = "awake"
                idle.choose()
              }
            }
          }

          Caption {
            Layout.topMargin: 8
            text: "When idle"
          }

          Repeater {
            model: idle.steps

            Rectangle {
              id: row
              required property var modelData
              readonly property bool current: idle.selected === modelData.key
              readonly property int value: idle.minutes[modelData.key] ?? 0

              Layout.fillWidth: true
              implicitHeight: 48
              radius: 6
              color: current ? idle.theme.lighterBackground : "transparent"
              opacity: idle.awake ? 0.5 : 1

              Column {
                anchors {
                  left: parent.left
                  leftMargin: 12
                  right: amount.left
                  rightMargin: 8
                  verticalCenter: parent.verticalCenter
                }

                Label {
                  width: parent.width
                  text: row.modelData.name
                }

                Detail {
                  width: parent.width
                  text: row.modelData.detail
                }
              }

              Label {
                id: amount
                anchors {
                  right: parent.right
                  rightMargin: 12
                  verticalCenter: parent.verticalCenter
                }
                color: row.value ? idle.theme.accent : idle.theme.foreground
                opacity: row.value ? 1 : 0.6
                text: (row.current ? "‹ " : "") + idle.duration(row.value) + (row.current ? " ›" : "")
              }

              MouseArea {
                cursorShape: Qt.PointingHandCursor
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onEntered: idle.selected = row.modelData.key
                onClicked: mouse => {
                  idle.selected = row.modelData.key
                  idle.shift(row.modelData.key, mouse.button === Qt.RightButton ? -1 : 1)
                }
                onWheel: wheel => idle.shift(row.modelData.key, wheel.angleDelta.y > 0 ? 1 : -1)
              }
            }
          }

          Detail {
            Layout.fillWidth: true
            Layout.topMargin: 4
            wrapMode: Text.Wrap
            text: "Each time counts from when the machine went idle. Apps playing video keep it awake on their own."
          }

          Caption {
            Layout.topMargin: 10
            text: "Night light"
          }

          Rectangle {
            Layout.fillWidth: true
            implicitHeight: 48
            radius: 6
            color: idle.selected === "night" ? idle.theme.lighterBackground : "transparent"

            Glyph {
              id: moon
              anchors {
                left: parent.left
                leftMargin: 12
                verticalCenter: parent.verticalCenter
              }
              font.pixelSize: 18
              color: idle.night.on ? idle.theme.yellow : idle.theme.foreground
              opacity: idle.night.on ? 1 : 0.6
              text: "\uf186"
            }

            Column {
              anchors {
                left: moon.right
                leftMargin: 14
                right: nightSwitch.left
                rightMargin: 8
                verticalCenter: parent.verticalCenter
              }

              Label {
                width: parent.width
                color: idle.night.on ? idle.theme.yellow : idle.theme.foreground
                text: "Night light"
              }

              Detail {
                width: parent.width
                text: idle.night.on ? `Warm from ${idle.night.start} to ${idle.night.end}` : "Off: the colours never change"
              }
            }

            Rectangle {
              id: nightSwitch
              anchors {
                right: parent.right
                rightMargin: 12
                verticalCenter: parent.verticalCenter
              }
              width: 44
              height: 24
              radius: 12
              color: idle.night.on ? idle.theme.yellow : idle.theme.background

              Rectangle {
                x: idle.night.on ? parent.width - width - 3 : 3
                anchors.verticalCenter: parent.verticalCenter
                width: 18
                height: 18
                radius: 9
                color: idle.night.on ? idle.theme.background : idle.theme.foreground
              }
            }

            MouseArea {
              cursorShape: Qt.PointingHandCursor
              anchors.fill: parent
              hoverEnabled: true
              onEntered: idle.selected = "night"
              onClicked: {
                idle.selected = "night"
                idle.toggleNight()
              }
            }
          }

          Repeater {
            model: idle.nightRows

            Rectangle {
              id: nightRow
              required property var modelData
              readonly property string key: "night." + modelData.key
              readonly property bool current: idle.selected === key

              Layout.fillWidth: true
              implicitHeight: 44
              radius: 6
              color: current ? idle.theme.lighterBackground : "transparent"
              opacity: idle.night.on ? 1 : 0.5

              Column {
                anchors {
                  left: parent.left
                  leftMargin: 12
                  right: setting.left
                  rightMargin: 8
                  verticalCenter: parent.verticalCenter
                }

                Label {
                  width: parent.width
                  text: nightRow.modelData.name
                }

                Detail {
                  width: parent.width
                  text: nightRow.modelData.detail
                }
              }

              Label {
                id: setting
                anchors {
                  right: parent.right
                  rightMargin: 12
                  verticalCenter: parent.verticalCenter
                }
                color: idle.night.on ? idle.theme.yellow : idle.theme.foreground
                readonly property string value: nightRow.modelData.key === "temperature"
                  ? idle.warmth(idle.night.temperature) : idle.night[nightRow.modelData.key]
                text: (nightRow.current ? "\u2039 " : "") + value + (nightRow.current ? " \u203a" : "")
              }

              MouseArea {
                cursorShape: Qt.PointingHandCursor
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onEntered: idle.selected = nightRow.key
                onClicked: mouse => {
                  idle.selected = nightRow.key
                  idle.shiftNight(nightRow.modelData.key, mouse.button === Qt.RightButton ? -1 : 1)
                }
                onWheel: wheel => idle.shiftNight(nightRow.modelData.key, wheel.angleDelta.y > 0 ? 1 : -1)
              }
            }
          }

          Detail {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: "↑↓ choose · ←→ change a time · Enter switches or lengthens · Esc closes"
          }

          Label {
            visible: !!idle.message
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: idle.theme.red
            text: idle.message
          }
        }
      }
    }
  }
}
