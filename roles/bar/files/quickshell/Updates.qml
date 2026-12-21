import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
  id: updates

  required property var theme
  required property font font
  required property var compositor
  property bool open: false
  property var report: null
  property string selected: "run"
  property string message: ""

  readonly property string command: Quickshell.env("HOME") + "/.local/bin/tess"
  readonly property var sections: [
    { key: "pacman", name: "Arch packages" },
    { key: "aur", name: "AUR packages" },
    { key: "tools", name: "mise tools" },
    { key: "firmware", name: "Firmware" }
  ]
  readonly property int total: sections.reduce((sum, s) => sum + (report?.[s.key]?.length ?? 0), 0)
  readonly property int pending: total - (report?.firmware?.length ?? 0)
  readonly property bool reboot: report?.reboot ?? false
  readonly property bool kernel: (report?.pacman ?? []).some(p => /^linux(-lts|-zen|-hardened)?$/.test(p.name))
  readonly property var news: report?.news ?? []
  readonly property var workstation: report?.workstation ?? null
  readonly property bool upToDate: !!report?.checked && !total && !reboot
  readonly property bool busy: checker.running || runner.running
  readonly property var items: {
    const list = ["run", "check"]
    if (report?.firmware?.length) list.push("firmware")
    news.forEach((_, index) => list.push("news." + index))
    return list
  }

  function toggle() {
    open = !open
    if (open) {
      selected = "run"
      message = ""
      if (!report?.checked || Date.now() - Date.parse(report.checked) > 30 * 60000) check()
      else if (!reader.running) reader.running = true
    }
  }

  function move(step) {
    const index = items.indexOf(selected)
    selected = items[(index + step + items.length) % items.length]
  }

  function check() {
    if (!checker.running) checker.running = true
  }

  function choose() {
    if (selected === "run") {
      if (!runner.running) runner.running = true
      open = false
    } else if (selected === "check") check()
    else if (selected === "firmware") {
      Quickshell.execDetached(["alacritty", "--class", "tess-update", "-e", "bash", "-c", "fwupdmgr update; read -p 'Press Enter to close.'"])
      open = false
    } else if (selected.startsWith("news.")) {
      const link = news[Number(selected.slice(5))].link
      if (/^https:\/\//.test(link)) Quickshell.execDetached(["xdg-open", link])
      open = false
    }
  }

  function ago(iso) {
    if (!iso) return "never checked"
    const minutes = Math.round((Date.now() - Date.parse(iso)) / 60000)
    if (minutes < 1) return "checked just now"
    if (minutes < 60) return `checked ${minutes} min ago`
    if (minutes < 1440) return `checked ${Math.round(minutes / 60)} h ago`
    return `checked ${Math.round(minutes / 1440)} days ago`
  }

  function when(iso) {
    return iso ? Qt.formatDateTime(new Date(iso), "yyyy-MM-dd HH:mm") : ""
  }

  function headline() {
    if (checker.running) return "Looking for updates…"
    if (runner.running) return "Updating in a terminal…"
    if (!report?.checked) return "Not checked yet"
    if (!total) return "Everything is up to date · " + ago(report.checked)
    return `${total} update${total === 1 ? "" : "s"} · ` + ago(report.checked)
  }

  IpcHandler {
    target: "updates"

    function toggle(): void {
      updates.toggle()
    }
  }

  component Reader: StdioCollector {
    onStreamFinished: {
      try {
        updates.report = JSON.parse(text)
      } catch (e) {
        if (text.trim()) updates.message = "tess update is not installed here"
      }
    }
  }

  Process {
    id: reader
    running: true
    command: [updates.command, "update", "status"]
    stdout: Reader {}
  }

  Process {
    id: checker
    command: [updates.command, "update", "check"]
    stdout: Reader {}
  }

  Process {
    id: runner
    command: ["alacritty", "--class", "tess-update", "-e", updates.command, "update", "run", "--hold"]
    onExited: if (!reader.running) reader.running = true
  }

  Timer {
    interval: 3 * 3600 * 1000
    running: true
    repeat: true
    triggeredOnStart: false
    onTriggered: updates.check()
  }

  Timer {
    interval: 2 * 60 * 1000
    running: true
    onTriggered: if (!updates.report?.checked || Date.now() - Date.parse(updates.report.checked) > 3 * 3600 * 1000) updates.check()
  }

  component Label: Text {
    color: updates.theme.foreground
    font.family: updates.font.family
    font.pixelSize: updates.font.pixelSize
    elide: Text.ElideRight
  }

  component Detail: Label {
    opacity: 0.6
    font.pixelSize: updates.font.pixelSize - 2
  }

  component Caption: Label {
    opacity: 0.6
    font.pixelSize: updates.font.pixelSize - 2
    font.capitalization: Font.AllUppercase
    font.letterSpacing: 1
  }

  component Action: Rectangle {
    id: action
    property string key
    property string text
    property string detail
    property color tint: updates.theme.foreground
    readonly property bool current: updates.selected === key

    Layout.fillWidth: true
    implicitHeight: detail ? 46 : 34
    radius: 6
    color: current ? updates.theme.lighterBackground : "transparent"

    Column {
      anchors {
        left: parent.left
        right: parent.right
        leftMargin: 12
        rightMargin: 12
        verticalCenter: parent.verticalCenter
      }

      Label {
        width: parent.width
        color: action.tint
        text: action.text
      }

      Detail {
        visible: !!action.detail
        width: parent.width
        text: action.detail
      }
    }

    MouseArea {
      cursorShape: Qt.PointingHandCursor
      anchors.fill: parent
      hoverEnabled: true
      onEntered: updates.selected = action.key
      onClicked: {
        updates.selected = action.key
        updates.choose()
      }
    }
  }

  LazyLoader {
    active: updates.open

    PanelWindow {
      screen: Quickshell.screens.find(s => s.name === updates.compositor.focusedScreen) ?? null
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "updates"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      MouseArea {
        anchors.fill: parent
        onClicked: updates.open = false
      }

      Rectangle {
        anchors {
          right: parent.right
          bottom: parent.bottom
          rightMargin: 8
          bottomMargin: 34
        }
        width: 480
        height: content.implicitHeight + 40
        color: updates.theme.background
        border.color: updates.theme.accent
        border.width: 2
        radius: 10
        focus: true

        MouseArea {
          anchors.fill: parent
        }

        Keys.onEscapePressed: updates.toggle()
        Keys.onPressed: event => {
          if (event.key === Qt.Key_Down || event.key === Qt.Key_J || event.key === Qt.Key_Tab) updates.move(1)
          else if (event.key === Qt.Key_Up || event.key === Qt.Key_K || event.key === Qt.Key_Backtab) updates.move(-1)
          else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) updates.choose()
          else return
          event.accepted = true
        }

        ColumnLayout {
          id: content
          anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: 20
          }
          spacing: 6

          Label {
            Layout.fillWidth: true
            Layout.bottomMargin: 2
            font.bold: true
            text: "System updates"
          }

          Label {
            Layout.fillWidth: true
            color: updates.total ? updates.theme.accent : updates.theme.foreground
            text: updates.headline()
          }

          Label {
            visible: updates.reboot || updates.kernel
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: updates.theme.yellow
            text: updates.reboot ? "A new kernel is installed: reboot to use it." : "This update brings a new kernel: reboot after it."
          }

          Repeater {
            model: updates.sections

            ColumnLayout {
              id: section
              required property var modelData
              readonly property var list: updates.report?.[modelData.key] ?? []

              visible: list.length > 0
              Layout.fillWidth: true
              Layout.topMargin: 6
              spacing: 1

              Caption {
                text: `${section.modelData.name} · ${section.list.length}`
              }

              Repeater {
                model: section.list.slice(0, 6)

                RowLayout {
                  required property var modelData
                  Layout.fillWidth: true
                  Layout.leftMargin: 12
                  Layout.rightMargin: 12

                  Label {
                    Layout.fillWidth: true
                    font.pixelSize: updates.font.pixelSize - 1
                    text: modelData.name
                  }

                  Detail {
                    Layout.maximumWidth: 260
                    elide: Text.ElideMiddle
                    text: modelData.old + " → " + modelData.new
                  }
                }
              }

              Detail {
                visible: section.list.length > 6
                Layout.leftMargin: 12
                text: `and ${section.list.length - 6} more`
              }
            }
          }

          Caption {
            Layout.topMargin: 10
            text: "Actions"
          }

          Action {
            key: "run"
            tint: updates.pending ? updates.theme.accent : updates.theme.foreground
            text: "▶  Update now"
            detail: "In a terminal: pacman, then the AUR, then mise. pacman asks for your password"
          }

          Action {
            key: "check"
            text: checker.running ? "Looking…" : "↻  Check again"
          }

          Action {
            visible: !!updates.report?.firmware?.length
            key: "firmware"
            text: "Update the firmware"
            detail: "fwupdmgr update, in a terminal; it asks before each device"
          }

          Caption {
            visible: updates.news.length > 0
            Layout.topMargin: 10
            text: "Arch news"
          }

          Repeater {
            model: updates.news

            Action {
              required property var modelData
              required property int index
              key: "news." + index
              tint: modelData.fresh ? updates.theme.yellow : updates.theme.foreground
              text: modelData.title
              detail: modelData.date + (modelData.fresh ? " · new since the last update: read it before updating" : "")
            }
          }

          Caption {
            Layout.topMargin: 10
            text: "This desktop"
          }

          ColumnLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 12
            Layout.rightMargin: 12
            spacing: 1

            Label {
              Layout.fillWidth: true
              text: updates.workstation?.name ?? "Version not recorded yet"
            }

            Detail {
              Layout.fillWidth: true
              wrapMode: Text.Wrap
              text: updates.workstation
                ? `${updates.workstation.commit.slice(0, 7)} · ${updates.when(updates.workstation.date)}`
                  + (updates.workstation.localChanges ? " · with changes not committed" : "")
                : "Run bootstrap.sh from this desktop's repository to record it"
            }

            Detail {
              visible: !!updates.workstation?.path
              Layout.fillWidth: true
              elide: Text.ElideMiddle
              text: `Applied from ${updates.workstation?.path ?? ""}: run its bootstrap.sh again after a git pull`
            }
          }

          Label {
            visible: !!updates.message || (updates.report?.errors?.length ?? 0) > 0
            Layout.fillWidth: true
            Layout.topMargin: 6
            wrapMode: Text.Wrap
            color: updates.theme.red
            text: updates.message || (updates.report?.errors ?? []).join("\n")
          }

          Detail {
            Layout.fillWidth: true
            Layout.topMargin: 10
            wrapMode: Text.Wrap
            text: "↑↓ choose · Enter runs it or opens the news · Esc closes. Checked every 3 hours."
          }
        }
      }
    }
  }
}
