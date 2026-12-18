import QtQuick
import Quickshell.Hyprland

QtObject {
  readonly property int focusedWorkspace: Hyprland.focusedWorkspace?.id ?? 0
  readonly property var occupiedWorkspaces: Hyprland.workspaces.values
    .filter(workspace => workspace.toplevels.values.length > 0)
    .map(workspace => workspace.id)

  function focusWorkspace(number) {
    Hyprland.dispatch(Hyprland.usingLua ? `hl.dsp.focus({ workspace = ${number} })` : `workspace ${number}`)
  }
}
