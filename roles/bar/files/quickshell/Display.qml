import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
  id: display

  required property var theme
  required property font font
  required property var compositor
  property bool open: false
  property var report: null
  property string selected: "layout"
  property int layoutChoice: 0
  property var picks: ({})
  property string message: ""

  readonly property string iconFont: "Font Awesome 7 Free"
  readonly property string command: Quickshell.env("HOME") + "/.local/bin/tess"
  readonly property var displays: report?.displays ?? []
  readonly property var layouts: report?.layouts ?? []
  readonly property var scales: report?.scales ?? [1, 1.25, 1.5, 1.6, 1.75, 2]
  readonly property var primary: displays[0] ?? null
  readonly property bool several: displays.length > 1
  readonly property var items: {
    const list = several ? ["layout"] : []
    for (const d of displays) list.push(d.name + ".power", d.name + ".mode", d.name + ".scale")
    return list
  }

  function toggle() {
    open = !open
    if (open) {
      message = ""
      picks = {}
      selected = ""
      refresh()
    }
  }

  function refresh() {
    if (!reader.running) reader.running = true
  }

  function move(step) {
    if (!items.length) return
    const index = items.indexOf(selected)
    selected = items[(Math.max(index, 0) + (index < 0 ? 0 : step) + items.length) % items.length]
  }

  function layoutName(layout) {
    const internal = primary?.internal
    return {
      "extend-right": "Extend right", "extend-left": "Extend left", "extend-above": "Extend above",
      mirror: "Mirror",
      "primary-only": internal ? "Laptop only" : `Only ${primary?.name ?? ""}`,
      "others-only": internal ? "External only" : "Only the others"
    }[layout] ?? layout
  }

  function pick(key) {
    const [name, field] = key.split(".")
    const d = displays.find(x => x.name === name)
    if (!d) return null
    return picks[key] ?? d[field]
  }

  function adjust(step) {
    if (selected === "layout") {
      layoutChoice = (layoutChoice + step + layouts.length) % layouts.length
      return true
    }
    const [name, field] = selected.split(".")
    const d = displays.find(x => x.name === name)
    if (!d || field === "power") return false
    const options = field === "mode" ? d.modes : scales
    const current = pick(selected)
    let index = options.findIndex(o => field === "mode" ? o === current : Math.abs(o - current) < 0.01)
    if (index < 0) index = 0
    else index = Math.min(options.length - 1, Math.max(0, index + step))
    picks = Object.assign({}, picks, { [selected]: options[index] })
    return true
  }

  function choose() {
    if (selected === "layout") {
      run(["display", "layout", layouts[layoutChoice]])
      return
    }
    const [name, field] = selected.split(".")
    const d = displays.find(x => x.name === name)
    if (!d) return
    if (field === "power") run(["display", "power", d.key, d.enabled ? "off" : "on"])
    else run(["display", field, d.key, String(pick(selected))])
  }

  function run(args) {
    writer.queue = writer.queue.concat([[command, ...args]])
    if (!writer.running) writer.flush()
  }

  IpcHandler {
    target: "display"

    function toggle(): void {
      display.toggle()
    }
  }

  Process {
    id: reader
    command: [display.command, "display", "status"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          display.report = JSON.parse(text)
          display.picks = {}
          display.layoutChoice = Math.max(0, display.layouts.indexOf(display.report.layout))
          if (!display.items.includes(display.selected)) display.selected = display.items[0] ?? ""
        } catch (e) {
          display.message = "tess display is not installed here"
        }
      }
    }
  }

  Process {
    id: writer
    property var queue: []

    function flush() {
      if (!queue.length) {
        display.refresh()
        return
      }
      command = queue[0]
      queue = queue.slice(1)
      running = true
    }

    stderr: StdioCollector {
      onStreamFinished: if (text.trim()) display.message = text.trim().split("\n").pop().replace(/^tess display: /, "")
    }
    onExited: code => {
      if (code === 0) display.message = ""
      flush()
    }
  }

  // Plugging or unplugging a display brings back the layout and modes saved for the ones now present.
  Process {
    id: restorer
    command: [display.command, "display", "apply", "--if-changed"]
    running: true
    onExited: if (display.open) display.refresh()
  }

  Timer {
    id: settle
    interval: 1500
    onTriggered: if (!restorer.running) restorer.running = true
  }

  Connections {
    target: Quickshell

    function onScreensChanged() {
      settle.restart()
    }
  }

  component Label: Text {
    color: display.theme.foreground
    font.family: display.font.family
    font.pixelSize: display.font.pixelSize
    elide: Text.ElideRight
  }

  component Detail: Label {
    opacity: 0.6
    font.pixelSize: display.font.pixelSize - 2
  }

  component Caption: Label {
    opacity: 0.6
    font.pixelSize: display.font.pixelSize - 2
    font.capitalization: Font.AllUppercase
    font.letterSpacing: 1
  }

  component Screen: Rectangle {
    property bool lit: true
    property bool main: false
    radius: 2
    color: lit ? (main ? display.theme.accent : display.theme.foreground) : "transparent"
    opacity: lit ? 0.85 : 0.4
    border.color: display.theme.foreground
    border.width: lit ? 0 : 1
  }

  LazyLoader {
    active: display.open

    PanelWindow {
      screen: Quickshell.screens.find(s => s.name === display.compositor.focusedScreen) ?? null
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "display"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      MouseArea {
        anchors.fill: parent
        onClicked: display.open = false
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
        color: display.theme.background
        border.color: display.theme.accent
        border.width: 2
        radius: 10
        focus: true

        MouseArea {
          anchors.fill: parent
        }

        Keys.onEscapePressed: display.toggle()
        Keys.onPressed: event => {
          if ((event.key === Qt.Key_Right || event.key === Qt.Key_L) && display.adjust(1)) {}
          else if ((event.key === Qt.Key_Left || event.key === Qt.Key_H) && display.adjust(-1)) {}
          else if (event.key === Qt.Key_Down || event.key === Qt.Key_J || event.key === Qt.Key_Tab) display.move(1)
          else if (event.key === Qt.Key_Up || event.key === Qt.Key_K || event.key === Qt.Key_Backtab) display.move(-1)
          else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) display.choose()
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
            text: "Displays"
          }

          Detail {
            visible: !display.several && display.displays.length > 0
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: "One display connected. Plug in another to extend, mirror or turn one off."
          }

          Caption {
            visible: display.several
            text: "Layout"
          }

          Rectangle {
            visible: display.several
            Layout.fillWidth: true
            implicitHeight: grid.implicitHeight + 16
            radius: 6
            color: display.selected === "layout" ? display.theme.lighterBackground : "transparent"

            GridLayout {
              id: grid
              anchors {
                left: parent.left
                right: parent.right
                verticalCenter: parent.verticalCenter
                margins: 8
              }
              columns: 3
              rowSpacing: 8
              columnSpacing: 8

              Repeater {
                model: display.layouts

                Rectangle {
                  id: box
                  required property string modelData
                  required property int index
                  readonly property bool active: display.report?.layout === modelData
                  readonly property bool focused: display.selected === "layout" && display.layoutChoice === index

                  Layout.fillWidth: true
                  implicitHeight: 82
                  radius: 6
                  color: display.theme.background
                  border.width: focused ? 2 : 1
                  border.color: focused ? display.theme.accent : Qt.rgba(display.theme.foreground.r, display.theme.foreground.g, display.theme.foreground.b, 0.25)

                  Item {
                    id: drawing
                    anchors {
                      top: parent.top
                      topMargin: 10
                      horizontalCenter: parent.horizontalCenter
                    }
                    width: 64
                    height: 36

                    Screen {
                      main: true
                      lit: box.modelData !== "others-only"
                      width: 28
                      height: 18
                      x: box.modelData === "extend-left" ? 34 : box.modelData === "mirror" ? 12 : box.modelData === "extend-above" ? 18 : 2
                      y: box.modelData === "extend-above" ? 18 : box.modelData === "mirror" ? 12 : 9
                    }

                    Screen {
                      lit: box.modelData !== "primary-only"
                      width: 28
                      height: 18
                      x: box.modelData === "extend-left" ? 2 : box.modelData === "mirror" ? 24 : box.modelData === "extend-above" ? 18 : 34
                      y: box.modelData === "extend-above" ? 0 : box.modelData === "mirror" ? 4 : 9
                    }
                  }

                  Label {
                    anchors {
                      bottom: parent.bottom
                      bottomMargin: 8
                      left: parent.left
                      right: parent.right
                      leftMargin: 4
                      rightMargin: 4
                    }
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: display.font.pixelSize - 2
                    color: box.active ? display.theme.accent : display.theme.foreground
                    font.bold: box.active
                    text: (box.active ? "✓ " : "") + display.layoutName(box.modelData)
                  }

                  MouseArea {
                    cursorShape: Qt.PointingHandCursor
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: {
                      display.selected = "layout"
                      display.layoutChoice = box.index
                    }
                    onClicked: display.choose()
                  }
                }
              }
            }
          }

          Repeater {
            model: display.displays

            ColumnLayout {
              id: monitor
              required property var modelData
              Layout.fillWidth: true
              Layout.topMargin: 8
              spacing: 2

              Caption {
                text: (monitor.modelData.internal ? "Laptop screen" : monitor.modelData.description || monitor.modelData.name)
                  + " · " + monitor.modelData.name
              }

              Repeater {
                model: ["power", "mode", "scale"]

                Rectangle {
                  id: row
                  required property string modelData
                  readonly property string key: monitor.modelData.name + "." + modelData
                  readonly property bool current: display.selected === key
                  readonly property var value: display.pick(key)
                  readonly property bool pending: display.picks[key] !== undefined
                    && String(display.picks[key]) !== String(monitor.modelData[modelData])

                  Layout.fillWidth: true
                  implicitHeight: 34
                  radius: 6
                  color: current ? display.theme.lighterBackground : "transparent"
                  opacity: modelData !== "power" && !monitor.modelData.enabled ? 0.5 : 1

                  Label {
                    anchors {
                      left: parent.left
                      leftMargin: 12
                      verticalCenter: parent.verticalCenter
                    }
                    text: ({ power: "Power", mode: "Resolution", scale: "Scale" })[row.modelData]
                  }

                  Label {
                    anchors {
                      right: parent.right
                      rightMargin: 12
                      verticalCenter: parent.verticalCenter
                    }
                    color: row.pending ? display.theme.yellow
                      : row.modelData === "power" && monitor.modelData.enabled ? display.theme.accent : display.theme.foreground
                    readonly property string shown: row.modelData === "power"
                      ? (monitor.modelData.enabled ? (monitor.modelData.mirrorOf ? "On · mirroring " + monitor.modelData.mirrorOf : "On") : "Off")
                      : row.modelData === "mode" ? String(row.value).replace("@", " · ").replace(/\.00$/, "") + " Hz"
                      : row.value + "×"
                    text: row.modelData === "power" || !row.current ? shown
                      : "‹ " + shown + " ›" + (row.pending ? "  Enter" : "")
                  }

                  MouseArea {
                    cursorShape: Qt.PointingHandCursor
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onEntered: display.selected = row.key
                    onClicked: mouse => {
                      display.selected = row.key
                      if (row.modelData === "power" || row.pending) display.choose()
                      else display.adjust(mouse.button === Qt.RightButton ? -1 : 1)
                    }
                    onWheel: wheel => {
                      display.selected = row.key
                      display.adjust(wheel.angleDelta.y > 0 ? 1 : -1)
                    }
                  }
                }
              }
            }
          }

          Detail {
            Layout.fillWidth: true
            Layout.topMargin: 10
            wrapMode: Text.Wrap
            text: "↑↓ choose · ←→ pick a layout, resolution or scale · Enter applies · Esc closes. Each display keeps its settings and the layout comes back when it is plugged in again."
          }

          Label {
            visible: !!display.message
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: display.theme.red
            text: display.message
          }
        }
      }
    }
  }
}
