import QtQuick
import Quickshell
import Quickshell.Io

Scope {
  id: recording

  property bool active: false
  property real since: 0
  property int seconds: 0
  readonly property string elapsed: `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, "0")}`

  function stop() {
    Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/tess", "capture", "record"])
  }

  IpcHandler {
    target: "recording"

    function started(): void {
      recording.since = Date.now()
      recording.seconds = 0
      recording.active = true
    }

    function stopped(): void {
      recording.active = false
    }
  }

  Process {
    running: true
    command: ["pgrep", "-x", "wf-recorder"]
    onExited: code => {
      if (code === 0 && !recording.active) {
        recording.since = Date.now()
        recording.active = true
      }
    }
  }

  Timer {
    interval: 1000
    running: recording.active
    repeat: true
    onTriggered: recording.seconds = Math.round((Date.now() - recording.since) / 1000)
  }
}
