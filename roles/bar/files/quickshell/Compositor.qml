import QtQuick
import Quickshell

Scope {
  readonly property int focusedWorkspace: backend.item?.focusedWorkspace ?? 0
  readonly property var occupiedWorkspaces: backend.item?.occupiedWorkspaces ?? []

  function focusWorkspace(number) {
    backend.item?.focusWorkspace(number)
  }

  LazyLoader {
    id: backend
    active: !!source
    source: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ? Qt.resolvedUrl("CompositorHyprland.qml") : ""
  }
}
