import QtQuick
import Qt.labs.folderlistmodel
import Quickshell

ShellRoot {
  id: root

  readonly property font barFont: Qt.font({ family: "Liberation Mono", pixelSize: 13 })
  readonly property int workspaceCount: 5

  Theme {
    id: theme
  }

  Settings {
    id: settings
  }

  Compositor {
    id: compositor
  }

  property list<QtObject> plugins: []

  Instantiator {
    onObjectAdded: (index, object) => root.plugins = [...root.plugins, object]
    onObjectRemoved: (index, object) => root.plugins = root.plugins.filter(plugin => plugin !== object)

    model: FolderListModel {
      folder: Qt.resolvedUrl("plugins")
      nameFilters: ["*.qml"]
      showDirs: false
    }

    delegate: LazyLoader {
      required property url fileUrl
      source: fileUrl
      // FolderListModel lists the parent folder when plugins/ is missing, and loading shell.qml there would loop.
      active: fileUrl.toString().startsWith(Qt.resolvedUrl("plugins/"))
    }
  }

  Wallpaper {
    id: wallpaper
    theme: theme
  }

  Screensaver {
    theme: theme
    font: Qt.font({ family: "Liberation Mono", pixelSize: 14 })
    wallpaper: wallpaper.path
  }

  Idle {
    id: idle
    theme: theme
    font: Qt.font({ family: "Liberation Mono", pixelSize: 13 })
    compositor: compositor
  }

  Launcher {
    id: launcher
    theme: theme
    font: Qt.font({ family: "Liberation Mono", pixelSize: 14 })
    compositor: compositor
  }

  Audio {
    id: audio
    theme: theme
    font: Qt.font({ family: "Liberation Mono", pixelSize: 14 })
    compositor: compositor
  }

  Osd {
    theme: theme
    font: Qt.font({ family: "Liberation Mono", pixelSize: 14 })
    audio: audio
    compositor: compositor
  }

  Network {
    id: network
    theme: theme
    font: Qt.font({ family: "Liberation Mono", pixelSize: 14 })
    compositor: compositor
  }

  Battery {
    id: battery
    theme: theme
    font: Qt.font({ family: "Liberation Mono", pixelSize: 14 })
    compositor: compositor
  }

  Bluetooth {
    id: bluetooth
    theme: theme
    font: Qt.font({ family: "Liberation Mono", pixelSize: 14 })
    compositor: compositor
  }

  Clocks {
    id: clocks
  }

  Calendar {
    id: calendar
    theme: theme
    font: Qt.font({ family: "Liberation Mono", pixelSize: 13 })
    clocks: clocks
    compositor: compositor
  }

  Weather {
    id: weather
    theme: theme
    font: Qt.font({ family: "Liberation Mono", pixelSize: 13 })
    compositor: compositor
  }

  Sysmon {
    id: sysmon
    theme: theme
    font: Qt.font({ family: "Liberation Mono", pixelSize: 13 })
    compositor: compositor
  }

  Clipboard {
    theme: theme
    font: Qt.font({ family: "Liberation Mono", pixelSize: 14 })
    compositor: compositor
  }

  Aws {
    theme: theme
    font: Qt.font({ family: "Liberation Mono", pixelSize: 13 })
    compositor: compositor
  }

  Sync {
    id: sync
    theme: theme
    font: Qt.font({ family: "Liberation Mono", pixelSize: 13 })
    compositor: compositor
  }

  Tunnels {
    id: tunnels
    theme: theme
    font: Qt.font({ family: "Liberation Mono", pixelSize: 13 })
    compositor: compositor
  }

  Recording {
    id: recording
  }

  Display {
    theme: theme
    font: Qt.font({ family: "Liberation Mono", pixelSize: 13 })
    compositor: compositor
  }

  Updates {
    id: updates
    theme: theme
    font: Qt.font({ family: "Liberation Mono", pixelSize: 13 })
    compositor: compositor
  }

  Services {
    theme: theme
    font: Qt.font({ family: "Liberation Mono", pixelSize: 13 })
    compositor: compositor
  }

  Notifications {
    id: notifications
    theme: theme
    font: Qt.font({ family: "Liberation Mono", pixelSize: 13 })
    compositor: compositor
  }

  Menu {
    theme: theme
    font: Qt.font({ family: "Liberation Mono", pixelSize: 15 })
    compositor: compositor
    launcher: launcher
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

          Item {
            width: 26
            height: 19

            Image {
              anchors.centerIn: parent
              width: 20
              height: 20
              sourceSize.width: 40
              sourceSize.height: 40
              source: Qt.resolvedUrl("Logo.svg")
              opacity: appsButton.containsMouse || launcher.open ? 1 : 0.85
            }

            MouseArea {
              id: appsButton
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: launcher.open ? launcher.open = false : launcher.show("")
            }
          }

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

        Row {
          anchors {
            right: parent.right
            rightMargin: 12
            verticalCenter: parent.verticalCenter
          }
          spacing: 14

          Repeater {
            model: root.plugins

            Loader {
              required property var modelData
              anchors.verticalCenter: parent.verticalCenter
              active: !!modelData.item?.barItem
              visible: active
              sourceComponent: modelData.item?.barItem ?? null
            }
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: sync.present
            color: sync.failing || sync.failure ? theme.red : sync.busy ? theme.accent : theme.foreground
            opacity: sync.busy || sync.failing ? 1 : 0.6
            font.family: "Font Awesome 7 Free"
            font.weight: Font.Black
            font.pixelSize: 12
            text: "\uf021"

            RotationAnimation on rotation {
              running: sync.busy
              from: 0
              to: 360
              duration: 1600
              loops: Animation.Infinite
            }

            MouseArea {
              cursorShape: Qt.PointingHandCursor
              anchors.fill: parent
              anchors.margins: -4
              onClicked: sync.toggle()
            }
          }

          Item {
            id: shield
            visible: tunnels.present
            anchors.verticalCenter: parent.verticalCenter
            width: shieldRow.implicitWidth
            height: shieldRow.implicitHeight

            Row {
              id: shieldRow
              spacing: 5

              Text {
                anchors.verticalCenter: parent.verticalCenter
                color: tunnels.active ? theme.accent : theme.foreground
                opacity: tunnels.active ? 1 : 0.6
                font.family: "Font Awesome 7 Free"
                font.weight: Font.Black
                font.pixelSize: 12
                text: "\uf3ed"
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: tunnels.active
                color: theme.accent
                font: root.barFont
                text: [tunnels.connectedVpn, tunnels.tailnet === "connected" ? "tailnet" : ""].filter(part => part).join(" · ")
              }
            }

            MouseArea {
              cursorShape: Qt.PointingHandCursor
              anchors.fill: parent
              anchors.margins: -4
              hoverEnabled: true
              onClicked: tunnels.toggle()
            }
          }

          Item {
            anchors.verticalCenter: parent.verticalCenter
            visible: recording.active
            width: recordingRow.implicitWidth
            height: recordingRow.implicitHeight

            Row {
              id: recordingRow
              spacing: 6

              Text {
                anchors.verticalCenter: parent.verticalCenter
                color: theme.red
                font.family: "Font Awesome 7 Free"
                font.weight: Font.Black
                font.pixelSize: 10
                text: "\uf111"
              }

              Text {
                color: theme.red
                font: root.barFont
                text: recording.elapsed
              }
            }

            MouseArea {
              anchors.fill: parent
              anchors.margins: -4
              cursorShape: Qt.PointingHandCursor
              onClicked: recording.stop()
            }
          }

          Row {
            anchors.verticalCenter: parent.verticalCenter
            visible: settings.sysmon_gauges
            spacing: 10

            Repeater {
              model: sysmon.gauges

              Item {
                id: gauge
                required property var modelData
                width: gaugeRow.implicitWidth
                height: gaugeRow.implicitHeight

                Row {
                  id: gaugeRow
                  spacing: 4

                  Text {
                    anchors.verticalCenter: parent.verticalCenter
                    color: gauge.modelData.colour
                    opacity: 0.85
                    font.family: "Font Awesome 7 Free"
                    font.weight: Font.Black
                    font.pixelSize: 10
                    text: gauge.modelData.glyph
                  }

                  Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 26
                    height: 6
                    radius: 3
                    color: theme.lighterBackground

                    Rectangle {
                      width: parent.width * Math.max(0.04, Math.min(1, gauge.modelData.level))
                      height: parent.height
                      radius: parent.radius
                      color: gauge.modelData.colour
                    }
                  }
                }

                MouseArea {
                  anchors.fill: parent
                  anchors.margins: -4
                  cursorShape: Qt.PointingHandCursor
                  onClicked: sysmon.toggle()
                }
              }
            }
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            color: theme.foreground
            opacity: networkMouse.containsMouse || network.open ? 1 : 0.85
            font.family: "Font Awesome 7 Free"
            font.weight: Font.Black
            font.pixelSize: 12
            text: "\uf1eb"

            MouseArea {
              id: networkMouse
              anchors.fill: parent
              anchors.margins: -4
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: network.toggle()
            }
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            color: idle.awake ? theme.accent : theme.foreground
            opacity: idleMouse.containsMouse || idle.open || idle.awake ? 1 : 0.6
            font.family: "Font Awesome 7 Free"
            font.weight: Font.Black
            font.pixelSize: 12
            text: "\uf0f4"

            MouseArea {
              id: idleMouse
              anchors.fill: parent
              anchors.margins: -4
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: idle.toggle()
            }
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: !!bluetooth.adapter
            color: bluetooth.active ? theme.accent : theme.foreground
            opacity: bluetoothMouse.containsMouse || bluetooth.open ? 1 : bluetooth.powered ? 0.85 : 0.5
            font.family: "Font Awesome 7 Brands"
            font.pixelSize: 12
            text: "\uf294"

            MouseArea {
              id: bluetoothMouse
              anchors.fill: parent
              anchors.margins: -4
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: bluetooth.toggle()
            }
          }

          Item {
            anchors.verticalCenter: parent.verticalCenter
            visible: battery.present
            width: batteryRow.implicitWidth
            height: batteryRow.implicitHeight

            Row {
              id: batteryRow
              spacing: 4

              Text {
                id: batteryText
                color: battery.low ? theme.red : battery.charging ? theme.accent : theme.foreground
                font.family: "Font Awesome 7 Free"
                font.weight: Font.Black
                font.pixelSize: 12
                text: battery.glyph()
              }

              Text {
                visible: battery.plugged
                anchors.verticalCenter: batteryText.verticalCenter
                color: battery.charging ? theme.accent : theme.foreground
                opacity: 0.7
                font.family: "Font Awesome 7 Free"
                font.weight: Font.Black
                font.pixelSize: 9
                text: "\uf0e7"
              }
            }

            MouseArea {
              anchors.fill: parent
              anchors.margins: -4
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: battery.toggle()
            }
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            color: theme.foreground
            opacity: speakerMouse.containsMouse || audio.open ? 1 : 0.85
            font.family: "Font Awesome 7 Free"
            font.weight: Font.Black
            font.pixelSize: 12
            text: audio.speaker(audio.sink)

            MouseArea {
              id: speakerMouse
              anchors.fill: parent
              anchors.margins: -4
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onWheel: wheel => audio.nudge("out", wheel.angleDelta.y > 0 ? audio.step : -audio.step)
              onClicked: audio.toggle()
            }
          }

          Item {
            anchors.verticalCenter: parent.verticalCenter
            visible: !!weather.report
            width: weatherRow.implicitWidth
            height: weatherRow.implicitHeight

            Row {
              id: weatherRow
              spacing: 6

              Text {
                anchors.verticalCenter: weatherTemperature.verticalCenter
                color: theme.foreground
                font.family: "Font Awesome 7 Free"
                font.weight: Font.Black
                font.pixelSize: 12
                text: weather.report ? weather.glyph(weather.report.current.code, weather.report.current.day) : ""
              }

              Text {
                id: weatherTemperature
                color: theme.foreground
                font: root.barFont
                text: weather.degrees(weather.report?.current?.temperature)
              }
            }

            MouseArea {
              anchors.fill: parent
              anchors.margins: -4
              cursorShape: Qt.PointingHandCursor
              onClicked: weather.toggle()
            }
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: !!clocks.pinned
            color: theme.foreground
            font: root.barFont
            text: clocks.pinned ? clocks.pinned.label + " " + Qt.formatDateTime(clocks.wallTime(clocks.pinned, clock.date), "HH:mm") : ""

            MouseArea {
              anchors.fill: parent
              anchors.margins: -4
              cursorShape: Qt.PointingHandCursor
              onClicked: calendar.toggle()
            }
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            color: theme.foreground
            font: root.barFont
            text: Qt.formatDateTime(clock.date, "ddd dd MMM HH:mm")

            MouseArea {
              anchors.fill: parent
              anchors.margins: -4
              cursorShape: Qt.PointingHandCursor
              onClicked: calendar.toggle()
            }
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            color: updates.reboot ? theme.yellow : updates.total ? theme.accent : theme.foreground
            opacity: updates.reboot || updates.total ? 1 : 0.6
            font.family: "Font Awesome 7 Free"
            font.weight: Font.Black
            font.pixelSize: 12
            text: updates.reboot ? "\uf2f9" : updates.total ? "\uf019" : "\uf058"

            MouseArea {
              anchors.fill: parent
              anchors.margins: -4
              cursorShape: Qt.PointingHandCursor
              onClicked: updates.toggle()
            }
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            color: notifications.unread > 0 ? theme.accent : theme.foreground
            opacity: bellMouse.containsMouse || notifications.open || notifications.unread > 0 ? 1 : 0.85
            font.family: "Font Awesome 7 Free"
            font.weight: Font.Black
            font.pixelSize: 12
            text: (notifications.quiet ? "\uf1f6" : "\uf0f3") + (notifications.unread > 0 ? " " + notifications.unread : "")

            MouseArea {
              id: bellMouse
              anchors.fill: parent
              anchors.margins: -4
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: notifications.toggle()
            }
          }
        }
      }
    }
  }
}
