import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
  id: keyboard

  required property var theme
  required property font font
  required property var compositor
  property bool open: false
  property string title: ""
  property var pages: []
  property int index: 0

  readonly property var page: pages[index] ?? null

  function show(name, list) {
    if (open && title === name) {
      open = false
      return
    }
    title = name
    pages = list
    index = 0
    open = true
  }

  function move(step) {
    if (pages.length) index = (index + step + pages.length) % pages.length
  }

  IpcHandler {
    target: "keyboard"

    // Not "show", which quickshell ipc call takes for its own subcommand; no JSON either, as it splits arguments at commas.
    function open(title: string, folder: string, layers: string): void {
      const pages = [{ name: "All layers", path: folder + "/overview.png", dark: true }]
      for (const layer of layers.split(" ").filter(name => name)) {
        pages.push({ name: layer.charAt(0).toUpperCase() + layer.slice(1), path: `${folder}/${layer}.png`, dark: false })
      }
      keyboard.show(title, pages)
    }
  }

  component Label: Text {
    color: keyboard.theme.foreground
    font.family: keyboard.font.family
    font.pixelSize: keyboard.font.pixelSize
    elide: Text.ElideRight
  }

  LazyLoader {
    active: keyboard.open

    PanelWindow {
      id: window

      screen: Quickshell.screens.find(s => s.name === keyboard.compositor.focusedScreen) ?? null
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "keyboard"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      MouseArea {
        anchors.fill: parent
        onClicked: keyboard.open = false
      }

      Rectangle {
        anchors.centerIn: parent
        width: window.width * 0.9
        height: window.height * 0.88
        color: keyboard.theme.background
        border.color: keyboard.theme.accent
        border.width: 2
        radius: 10
        focus: true

        MouseArea {
          anchors.fill: parent
        }

        Keys.onEscapePressed: keyboard.open = false
        Keys.onPressed: event => {
          if (event.key === Qt.Key_Right || event.key === Qt.Key_L || event.key === Qt.Key_Down || event.key === Qt.Key_J || event.key === Qt.Key_Tab) keyboard.move(1)
          else if (event.key === Qt.Key_Left || event.key === Qt.Key_H || event.key === Qt.Key_Up || event.key === Qt.Key_K || event.key === Qt.Key_Backtab) keyboard.move(-1)
          else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9 && event.key - Qt.Key_1 < keyboard.pages.length) keyboard.index = event.key - Qt.Key_1
          else return
          event.accepted = true
        }

        ColumnLayout {
          anchors {
            fill: parent
            margins: 20
          }
          spacing: 12

          Label {
            Layout.fillWidth: true
            font.bold: true
            text: keyboard.title
          }

          Row {
            visible: keyboard.pages.length > 1
            spacing: 6

            Repeater {
              model: keyboard.pages

              Rectangle {
                id: tab
                required property var modelData
                required property int index
                readonly property bool current: keyboard.index === index

                width: label.implicitWidth + 20
                height: label.implicitHeight + 10
                radius: 6
                color: current ? keyboard.theme.lighterBackground : "transparent"
                border.color: current ? keyboard.theme.accent : "transparent"
                border.width: 1

                Label {
                  id: label
                  anchors.centerIn: parent
                  color: tab.current ? keyboard.theme.accent : keyboard.theme.foreground
                  text: (tab.index + 1) + " " + tab.modelData.name
                }

                MouseArea {
                  cursorShape: Qt.PointingHandCursor
                  anchors.fill: parent
                  hoverEnabled: true
                  onEntered: keyboard.index = tab.index
                }
              }
            }
          }

          Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 6
            color: keyboard.page?.dark ? "#0d1117" : "#ffffff"

            Image {
              anchors {
                fill: parent
                margins: 12
              }
              source: keyboard.page ? "file://" + keyboard.page.path : ""
              fillMode: Image.PreserveAspectFit
              smooth: true
              asynchronous: true
            }
          }

          Label {
            opacity: 0.6
            font.pixelSize: keyboard.font.pixelSize - 2
            text: keyboard.pages.length > 1 ? "←→ or 1–" + keyboard.pages.length + " change the layer · Esc closes" : "Esc closes"
          }
        }
      }
    }
  }
}
