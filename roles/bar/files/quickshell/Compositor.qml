import QtQuick
import Quickshell

Scope {
  readonly property int focusedWorkspace: backend.item?.focusedWorkspace ?? 0
  readonly property var occupiedWorkspaces: backend.item?.occupiedWorkspaces ?? []
  readonly property string focusedScreen: backend.item?.focusedScreen ?? ""
  readonly property var bindings: backend.item?.bindings ?? []

  function focusWorkspace(number) {
    backend.item?.focusWorkspace(number)
  }

  function refreshBindings() {
    backend.item?.refreshBindings()
  }

  function runBinding(description) {
    backend.item?.runBinding(description)
  }

  function exit() {
    backend.item?.exit()
  }

  function lock() {
    backend.item?.lock()
  }

  function paste() {
    backend.item?.paste()
  }

  LazyLoader {
    id: backend
    active: !!source
    source: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ? Qt.resolvedUrl("CompositorHyprland.qml") : ""
  }
}
