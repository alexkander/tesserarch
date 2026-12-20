import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

QtObject {
  id: backend

  readonly property int focusedWorkspace: Hyprland.focusedWorkspace?.id ?? 0
  readonly property var occupiedWorkspaces: Hyprland.workspaces.values
    .filter(workspace => workspace.toplevels.values.length > 0)
    .map(workspace => workspace.id)
  readonly property string focusedScreen: Hyprland.focusedMonitor?.name ?? ""
  property var bindings: []

  readonly property var modifiers: [[64, "SUPER"], [4, "CTRL"], [1, "SHIFT"], [8, "ALT"]]

  function focusWorkspace(number) {
    Hyprland.dispatch(`hl.dsp.focus({ workspace = ${number} })`)
  }

  function refreshBindings() {
    bindingsReader.running = true
  }

  function runBinding(description) {
    Hyprland.dispatch(`tesserarch_bindings[${JSON.stringify(description)}]`)
  }

  function exit() {
    Hyprland.dispatch("hl.dsp.exit()")
  }

  function lock() {
    Quickshell.execDetached(["sh", "-c", "pidof hyprlock || hyprlock"])
  }

  // Shift+Insert pastes in GTK, Qt, browsers and terminals alike; Alacritty takes it from the primary selection.
  function paste() {
    pasteKey.state = "down"
    pasteKey.restart()
  }

  property Timer pasteKey: Timer {
    property string state: "down"
    interval: state === "down" ? 150 : 50
    onTriggered: {
      Hyprland.dispatch(`hl.dsp.send_key_state({ mods = "SHIFT", key = "Insert", state = "${state}" })`)
      if (state === "down") {
        state = "up"
        restart()
      }
    }
  }

  property Process bindingsReader: Process {
    running: true
    command: ["hyprctl", "binds", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        const found = []
        const seen = {}
        for (const bind of JSON.parse(text)) {
          if (!bind.description || bind.key.startsWith("XF86") || seen[bind.description]) continue
          seen[bind.description] = true
          const names = backend.modifiers.filter(([bit]) => bind.modmask & bit).map(([, name]) => name)
          found.push({ description: bind.description, keys: [...names, bind.key.length === 1 ? bind.key.toUpperCase() : bind.key].join(" + ") })
        }
        backend.bindings = found
      }
    }
  }
}
