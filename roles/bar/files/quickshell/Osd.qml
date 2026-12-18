import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
  id: osd

  required property var theme
  required property font font
  required property var audio
  required property var compositor
  property string kind: ""
  property bool shown: false
  property real brightness: 0

  readonly property var micAudio: audio.source?.audio ?? null
  readonly property real level: kind === "volume" ? audio.volume : kind === "microphone" ? (micAudio?.volume ?? 0) : brightness
  readonly property bool off: kind === "volume" ? audio.muted : kind === "microphone" ? (micAudio?.muted ?? true) : false
  readonly property string glyph: kind === "volume" ? audio.speaker(audio.sink) : kind === "microphone" ? (off ? "\uf131" : "\uf130") : "\uf185"

  function show(what) {
    kind = what
    shown = true
    hide.restart()
  }

  IpcHandler {
    target: "osd"

    function volume(): void {
      osd.show("volume")
    }

    function microphone(): void {
      osd.show("microphone")
    }

    function brightness(): void {
      if (!reader.running) reader.running = true
    }
  }

  Process {
    id: reader
    command: ["brightnessctl", "-m"]
    stdout: StdioCollector {
      onStreamFinished: {
        const fields = text.trim().split("\n")[0]?.split(",") ?? []
        const current = Number(fields[2])
        const maximum = Number(fields[4])
        if (!(maximum > 0)) return
        // The keys step brightness with brightnessctl -e4, so the level shown is on that same curve.
        osd.brightness = Math.pow(current / maximum, 1 / 4)
        osd.show("brightness")
      }
    }
  }

  Timer {
    id: hide
    interval: 1500
    onTriggered: osd.shown = false
  }

  LazyLoader {
    active: osd.shown

    PanelWindow {
      screen: Quickshell.screens.find(s => s.name === osd.compositor.focusedScreen) ?? null
      anchors.bottom: true
      margins.bottom: 90
      implicitWidth: 320
      implicitHeight: 56
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      mask: Region {}
      WlrLayershell.namespace: "osd"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      Rectangle {
        anchors.fill: parent
        color: osd.theme.background
        border.color: osd.theme.accent
        border.width: 2
        radius: 10

        RowLayout {
          anchors {
            fill: parent
            leftMargin: 18
            rightMargin: 18
          }
          spacing: 14

          Text {
            Layout.preferredWidth: 22
            horizontalAlignment: Text.AlignHCenter
            color: osd.off ? osd.theme.red : osd.theme.foreground
            font.family: "Font Awesome 7 Free"
            font.weight: Font.Black
            font.pixelSize: 16
            text: osd.glyph
          }

          Rectangle {
            Layout.fillWidth: true
            implicitHeight: 8
            radius: 4
            color: osd.theme.lighterBackground

            Rectangle {
              width: parent.width * Math.max(0, Math.min(1, osd.level))
              height: parent.height
              radius: parent.radius
              color: osd.off ? Qt.alpha(osd.theme.foreground, 0.35) : osd.theme.accent
              Behavior on width {
                NumberAnimation {
                  duration: 80
                }
              }
            }
          }

          Text {
            Layout.preferredWidth: 46
            horizontalAlignment: Text.AlignRight
            color: osd.off ? osd.theme.red : osd.theme.foreground
            font.family: osd.font.family
            font.pixelSize: osd.font.pixelSize
            text: osd.off ? "Muted" : Math.round(osd.level * 100) + "%"
          }
        }
      }
    }
  }
}
