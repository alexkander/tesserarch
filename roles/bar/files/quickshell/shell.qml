import QtQuick
import Quickshell

ShellRoot {
  id: root

  readonly property font barFont: Qt.font({ family: "Liberation Mono", pixelSize: 13 })
  readonly property int workspaceCount: 5

  Theme {
    id: theme
  }

  Compositor {
    id: compositor
  }

  Wallpaper {
    theme: theme
  }

  SystemClock {
    id: clock
    precision: SystemClock.Minutes
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      required property var modelData

      screen: modelData
      anchors {
        left: true
        right: true
        bottom: true
      }
      implicitHeight: 26
      color: theme.barBackground

      Rectangle {
        id: border
        anchors {
          left: parent.left
          right: parent.right
          top: parent.top
        }
        height: 1
        color: theme.lighterBackground
      }

      Item {
        anchors {
          left: parent.left
          right: parent.right
          top: border.bottom
          bottom: parent.bottom
        }

        Row {
          anchors {
            left: parent.left
            leftMargin: 8
            verticalCenter: parent.verticalCenter
          }
          spacing: 4

          Repeater {
            model: root.workspaceCount

            Rectangle {
              required property int index
              readonly property int number: index + 1
              readonly property bool focused: compositor.focusedWorkspace === number
              readonly property bool occupied: compositor.occupiedWorkspaces.includes(number)

              width: 22
              height: 19
              radius: 4
              color: focused ? theme.accent : "transparent"

              Text {
                anchors.centerIn: parent
                color: parent.focused ? theme.background : theme.foreground
                opacity: parent.focused || parent.occupied ? 1 : 0.4
                font: root.barFont
                text: parent.number
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: compositor.focusWorkspace(parent.number)
              }
            }
          }
        }

        Text {
          anchors {
            right: parent.right
            rightMargin: 12
            verticalCenter: parent.verticalCenter
          }
          color: theme.foreground
          font: root.barFont
          text: Qt.formatDateTime(clock.date, "ddd dd MMM HH:mm")
        }
      }
    }
  }
}
