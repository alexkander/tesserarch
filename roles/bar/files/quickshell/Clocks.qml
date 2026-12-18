import QtQuick
import Quickshell
import Quickshell.Io

Scope {
  id: clocks

  property var zones: []
  readonly property var pinned: zones.find(z => z.pinned) ?? null

  function reload() {
    if (!lister.running) lister.running = true
  }

  function offset(zone, date) {
    let minutes = zone.offsets[0]?.offset ?? 0
    for (const change of zone.offsets) {
      if (change.from <= date.getTime()) minutes = change.offset
    }
    return minutes
  }

  // Qt's JavaScript has no time zones: the returned Date's local fields hold the zone's wall time.
  function wallTime(zone, date) {
    return new Date(date.getTime() + (offset(zone, date) + date.getTimezoneOffset()) * 60000)
  }

  function difference(zone, date) {
    const hours = (offset(zone, date) + date.getTimezoneOffset()) / 60
    if (hours === 0) return "same time"
    const amount = Number.isInteger(hours) ? Math.abs(hours) : Math.abs(hours).toFixed(1)
    return (hours > 0 ? "+" : "−") + amount + " h"
  }

  IpcHandler {
    target: "clocks"

    function reload(): void {
      clocks.reload()
    }
  }

  Timer {
    interval: 60 * 60 * 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: clocks.reload()
  }

  Process {
    id: lister
    command: [Quickshell.env("HOME") + "/.local/bin/tess", "clock", "list", "--json"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          clocks.zones = JSON.parse(text)
        } catch (e) {
        }
      }
    }
  }
}
