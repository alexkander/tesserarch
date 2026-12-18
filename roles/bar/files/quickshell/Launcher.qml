import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
  id: launcher

  required property var theme
  required property font font
  required property var compositor
  property bool open: false
  property string query: ""

  readonly property int columns: 7
  readonly property bool keysMode: query.startsWith("?")
  readonly property string words: (keysMode ? query.slice(1) : query).trim().toLowerCase()
  readonly property var apps: DesktopEntries.applications.values
    .filter(app => !app.noDisplay && [app.name, app.genericName, ...(app.keywords ?? [])]
      .some(text => (text ?? "").toLowerCase().includes(words)))
    .sort((a, b) => a.name.localeCompare(b.name))
  readonly property var bindings: compositor.bindings
    .filter(binding => (binding.description + " " + binding.keys).toLowerCase().includes(words))
  readonly property int count: keysMode ? bindings.length : apps.length

  function show(text) {
    query = text
    compositor.refreshBindings()
    open = true
  }

  function activate(index) {
    if (index < 0 || index >= count) return
    open = false
    if (keysMode) compositor.runBinding(bindings[index].description)
    else apps[index].execute()
  }

  IpcHandler {
    target: "launcher"

    function toggle(): void {
      launcher.open ? launcher.open = false : launcher.show("")
    }

    function keys(): void {
      launcher.open && launcher.keysMode ? launcher.open = false : launcher.show("?")
    }
  }

  LazyLoader {
    active: launcher.open

    PanelWindow {
      screen: Quickshell.screens.find(s => s.name === launcher.compositor.focusedScreen) ?? null
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "launcher"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      MouseArea {
        anchors.fill: parent
        onClicked: launcher.open = false
      }

      Rectangle {
        anchors.centerIn: parent
        width: launcher.columns * 134 + 52
        height: 600
        color: launcher.theme.background
        border.color: launcher.theme.accent
        border.width: 2
        radius: 10

        MouseArea {
          anchors.fill: parent
        }

        Rectangle {
          id: searchBox
          anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: 24
          }
          height: 40
          radius: 6
          color: launcher.theme.lighterBackground

          TextInput {
            id: search
            anchors {
              fill: parent
              leftMargin: 12
              rightMargin: 12
            }
            verticalAlignment: TextInput.AlignVCenter
            color: launcher.theme.foreground
            selectionColor: launcher.theme.accent
            font: launcher.font
            focus: true
            Component.onCompleted: text = launcher.query
            onTextChanged: {
              launcher.query = text
              grid.currentIndex = 0
              list.currentIndex = 0
            }
            Keys.onEscapePressed: launcher.open = false
            Keys.onReturnPressed: launcher.activate(launcher.keysMode ? list.currentIndex : grid.currentIndex)
            Keys.onEnterPressed: launcher.activate(launcher.keysMode ? list.currentIndex : grid.currentIndex)
            Keys.onUpPressed: launcher.keysMode ? list.decrementCurrentIndex() : grid.moveCurrentIndexUp()
            Keys.onDownPressed: launcher.keysMode ? list.incrementCurrentIndex() : grid.moveCurrentIndexDown()
            Keys.onTabPressed: launcher.keysMode ? list.incrementCurrentIndex() : grid.moveCurrentIndexRight()
            Keys.onBacktabPressed: launcher.keysMode ? list.decrementCurrentIndex() : grid.moveCurrentIndexLeft()
            Keys.onPressed: event => {
              if (launcher.keysMode) return
              if (event.key === Qt.Key_Left && !search.text) grid.moveCurrentIndexLeft()
              else if (event.key === Qt.Key_Right && cursorPosition === text.length) grid.moveCurrentIndexRight()
              else return
              event.accepted = true
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              visible: !search.text
              color: launcher.theme.foreground
              opacity: 0.5
              font: launcher.font
              text: "Search apps…   ? for keybindings"
            }
          }
        }

        Text {
          anchors {
            top: searchBox.bottom
            horizontalCenter: parent.horizontalCenter
            topMargin: 40
          }
          visible: launcher.count === 0
          color: launcher.theme.foreground
          opacity: 0.5
          font: launcher.font
          text: "Nothing matches"
        }

        GridView {
          id: grid
          visible: !launcher.keysMode
          anchors {
            top: searchBox.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            topMargin: 16
            leftMargin: 26
            rightMargin: 26
            bottomMargin: 16
          }
          cellWidth: 134
          cellHeight: 124
          clip: true
          model: launcher.keysMode ? [] : launcher.apps
          highlightMoveDuration: 0
          highlight: Rectangle {
            color: launcher.theme.lighterBackground
            border.color: launcher.theme.accent
            border.width: 1
            radius: 8
          }

          delegate: Item {
            required property var modelData
            required property int index

            width: grid.cellWidth
            height: grid.cellHeight

            Image {
              id: icon
              anchors.horizontalCenter: parent.horizontalCenter
              y: 14
              width: 56
              height: 56
              sourceSize.width: 112
              sourceSize.height: 112
              source: modelData.icon.startsWith("/") ? "file://" + modelData.icon : Quickshell.iconPath(modelData.icon, "application-x-executable")
            }

            Text {
              anchors {
                top: icon.bottom
                topMargin: 8
                horizontalCenter: parent.horizontalCenter
              }
              width: parent.width - 12
              horizontalAlignment: Text.AlignHCenter
              wrapMode: Text.Wrap
              maximumLineCount: 2
              elide: Text.ElideRight
              color: launcher.theme.foreground
              font: launcher.font
              text: modelData.name
            }

            MouseArea {
              cursorShape: Qt.PointingHandCursor
              anchors.fill: parent
              hoverEnabled: true
              onEntered: grid.currentIndex = index
              onClicked: launcher.activate(index)
            }
          }
        }

        ListView {
          id: list
          visible: launcher.keysMode
          anchors {
            top: searchBox.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            topMargin: 16
            leftMargin: 24
            rightMargin: 24
            bottomMargin: 16
          }
          clip: true
          model: launcher.keysMode ? launcher.bindings : []
          highlightMoveDuration: 0
          highlight: Rectangle {
            color: launcher.theme.lighterBackground
            border.color: launcher.theme.accent
            border.width: 1
            radius: 6
          }

          delegate: Item {
            required property var modelData
            required property int index

            width: list.width
            height: 36

            Text {
              anchors {
                left: parent.left
                leftMargin: 14
                verticalCenter: parent.verticalCenter
              }
              color: list.currentIndex === index ? launcher.theme.accent : launcher.theme.foreground
              font: launcher.font
              text: modelData.description
            }

            Text {
              anchors {
                right: parent.right
                rightMargin: 14
                verticalCenter: parent.verticalCenter
              }
              color: launcher.theme.foreground
              opacity: 0.6
              font: launcher.font
              text: modelData.keys
            }

            MouseArea {
              cursorShape: Qt.PointingHandCursor
              anchors.fill: parent
              hoverEnabled: true
              onEntered: list.currentIndex = index
              onClicked: launcher.activate(index)
            }
          }
        }
      }
    }
  }
}
