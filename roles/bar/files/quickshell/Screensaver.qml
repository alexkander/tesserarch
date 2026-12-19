import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
  id: saver

  required property var theme
  required property font font
  required property string wallpaper
  property bool active: false

  IpcHandler {
    target: "screensaver"

    function start(): void {
      saver.active = true
    }

    function stop(): void {
      saver.active = false
    }
  }

  LazyLoader {
    active: saver.active

    Variants {
      model: Quickshell.screens

      PanelWindow {
        id: window

        required property var modelData
        property bool armed: false

        screen: modelData
        anchors {
          top: true
          bottom: true
          left: true
          right: true
        }
        exclusionMode: ExclusionMode.Ignore
        color: "black"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "screensaver"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        // The window appears under a resting pointer, which reports a move; only later ones end it.
        Timer {
          interval: 1500
          running: true
          onTriggered: window.armed = true
        }

        Image {
          id: picture
          anchors.centerIn: parent
          width: parent.width
          height: parent.height
          visible: saver.wallpaper !== ""
          source: saver.wallpaper ? "file://" + saver.wallpaper : ""
          fillMode: Image.PreserveAspectCrop
          sourceSize: Qt.size(window.width, window.height)
          asynchronous: true
          opacity: 0
          Component.onCompleted: opacity = 0.35

          Behavior on opacity {
            NumberAnimation {
              duration: 3000
            }
          }

          SequentialAnimation on scale {
            loops: Animation.Infinite
            NumberAnimation {
              from: 1
              to: 1.12
              duration: 90000
              easing.type: Easing.InOutSine
            }
            NumberAnimation {
              from: 1.12
              to: 1
              duration: 90000
              easing.type: Easing.InOutSine
            }
          }
        }

        Column {
          id: clock
          spacing: 4
          opacity: 0
          x: (window.width - width) / 2
          y: (window.height - height) / 2

          function wander() {
            x = Math.random() * Math.max(0, window.width - width)
            y = Math.random() * Math.max(0, window.height - height)
          }

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            color: saver.theme.foreground
            font.family: saver.font.family
            font.pixelSize: 96
            text: Qt.formatTime(time.date, "HH:mm")
          }

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            color: saver.theme.foreground
            opacity: 0.7
            font.family: saver.font.family
            font.pixelSize: 22
            text: Qt.formatDate(time.date, "dddd d MMMM")
          }

          Component.onCompleted: opacity = 0.85

          Behavior on opacity {
            NumberAnimation {
              duration: 1500
            }
          }
        }

        // Moving the clock now and then keeps it from marking an OLED panel.
        SequentialAnimation {
          running: true
          loops: Animation.Infinite
          PauseAnimation {
            duration: 30000
          }
          NumberAnimation {
            target: clock
            property: "opacity"
            to: 0
            duration: 1500
          }
          ScriptAction {
            script: clock.wander()
          }
          NumberAnimation {
            target: clock
            property: "opacity"
            to: 0.85
            duration: 1500
          }
        }

        SystemClock {
          id: time
          precision: SystemClock.Minutes
        }

        Item {
          anchors.fill: parent
          focus: true
          Keys.onPressed: event => {
            event.accepted = true
            saver.active = false
          }
        }

        MouseArea {
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.BlankCursor
          onPositionChanged: if (window.armed) saver.active = false
          onPressed: saver.active = false
        }
      }
    }
  }
}
