import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
  id: aws

  required property var theme
  required property font font
  required property var compositor
  property bool open: false
  property bool loaded: false
  property var entries: []
  property string selected: ""
  property string message: ""
  property bool fresh: false

  readonly property string command: Quickshell.env("HOME") + "/.local/bin/tess"
  readonly property var profiles: entries.filter(e => e.sso)
  readonly property var items: profiles.map(e => e.name)

  function toggle() {
    open = !open
    if (open) {
      message = ""
      fresh = true
      reload()
    }
  }

  function reload() {
    if (!lister.running) lister.running = true
  }

  function move(step) {
    if (!items.length) return
    const index = items.indexOf(selected)
    selected = items[index < 0 ? 0 : (index + step + items.length) % items.length]
  }

  function choose() {
    if (!items.includes(selected)) return
    open = false
    Quickshell.execDetached([command, "aws", "login", selected])
  }

  function stateText(entry) {
    if (entry.state === "valid") return "Valid until " + Qt.formatDateTime(new Date(entry.expires), "HH:mm")
    if (entry.state === "expired") return "Expired"
    return "Not logged in"
  }

  function detail(entry) {
    return [entry.account, entry.role, entry.region].filter(part => part).join(" · ")
  }

  onItemsChanged: if (!items.includes(selected)) selected = items[0] ?? ""

  IpcHandler {
    target: "aws"

    function toggle(): void {
      aws.toggle()
    }
  }

  Process {
    id: lister
    command: [aws.command, "aws", "list", "--json"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          aws.entries = JSON.parse(text)
        } catch (e) {
          aws.entries = []
        }
        aws.loaded = true
        if (aws.fresh) aws.selected = aws.profiles.find(e => e.state !== "valid")?.name ?? aws.items[0] ?? ""
        aws.fresh = false
      }
    }
    stderr: StdioCollector {
      // tess answers with its usage when the module that brings the command is not installed.
      onStreamFinished: if (text.trim()) aws.message = text.startsWith("usage: tess ") ? "Enable the aws module: tess module enable aws" : text.trim().split("\n").pop()
    }
  }

  component Label: Text {
    color: aws.theme.foreground
    font.family: aws.font.family
    font.pixelSize: aws.font.pixelSize
    elide: Text.ElideRight
  }

  component Detail: Label {
    opacity: 0.6
    font.pixelSize: aws.font.pixelSize - 2
  }

  LazyLoader {
    active: aws.open

    PanelWindow {
      id: window

      screen: Quickshell.screens.find(s => s.name === aws.compositor.focusedScreen) ?? null
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "aws"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      MouseArea {
        anchors.fill: parent
        onClicked: aws.open = false
      }

      Rectangle {
        anchors {
          right: parent.right
          bottom: parent.bottom
          rightMargin: 8
          bottomMargin: 34
        }
        width: 420
        height: Math.min(view.contentHeight + 40, window.height * 0.85)
        color: aws.theme.background
        border.color: aws.theme.accent
        border.width: 2
        radius: 10
        focus: true

        MouseArea {
          anchors.fill: parent
        }

        Keys.onEscapePressed: aws.toggle()
        Keys.onPressed: event => {
          if (event.key === Qt.Key_Down || event.key === Qt.Key_J || event.key === Qt.Key_Tab) aws.move(1)
          else if (event.key === Qt.Key_Up || event.key === Qt.Key_K || event.key === Qt.Key_Backtab) aws.move(-1)
          else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) aws.choose()
          else return
          event.accepted = true
        }

        Flickable {
          id: view
          anchors {
            fill: parent
            margins: 20
          }
          contentHeight: content.implicitHeight
          clip: true
          boundsBehavior: Flickable.StopAtBounds

          ColumnLayout {
            id: content
            width: view.width
            spacing: 4

            Label {
              Layout.fillWidth: true
              Layout.bottomMargin: 8
              font.bold: true
              text: "AWS SSO"
            }

            Label {
              visible: aws.loaded && aws.profiles.length === 0
              Layout.fillWidth: true
              wrapMode: Text.Wrap
              opacity: 0.6
              text: "No SSO profiles in ~/.aws/config. Add one in a terminal with: aws configure sso"
            }

            Repeater {
              model: aws.profiles

              Rectangle {
                id: row
                required property var modelData
                readonly property bool current: aws.selected === modelData.name
                readonly property bool valid: modelData.state === "valid"

                onCurrentChanged: if (current) {
                  if (y < view.contentY) view.contentY = y
                  else if (y + height > view.contentY + view.height) view.contentY = y + height - view.height
                }
                Layout.fillWidth: true
                implicitHeight: 54
                radius: 6
                color: current ? aws.theme.lighterBackground : "transparent"
                border.color: valid ? Qt.alpha(aws.theme.accent, 0.5) : "transparent"
                border.width: 1

                Column {
                  anchors {
                    left: parent.left
                    leftMargin: 12
                    right: state.left
                    rightMargin: 8
                    verticalCenter: parent.verticalCenter
                  }

                  Label {
                    width: parent.width
                    color: row.valid ? aws.theme.accent : aws.theme.foreground
                    text: row.modelData.name
                  }

                  Detail {
                    width: parent.width
                    text: aws.detail(row.modelData)
                  }
                }

                Detail {
                  id: state
                  anchors {
                    right: parent.right
                    rightMargin: 12
                    verticalCenter: parent.verticalCenter
                  }
                  opacity: 1
                  color: row.valid ? aws.theme.accent : row.modelData.state === "expired" ? aws.theme.red : aws.theme.foreground
                  text: aws.stateText(row.modelData)
                }

                MouseArea {
                  cursorShape: Qt.PointingHandCursor
                  anchors.fill: parent
                  hoverEnabled: true
                  onEntered: aws.selected = row.modelData.name
                  onClicked: {
                    aws.selected = row.modelData.name
                    aws.choose()
                  }
                }
              }
            }

            Label {
              visible: !!aws.message
              Layout.fillWidth: true
              wrapMode: Text.Wrap
              color: aws.theme.red
              text: aws.message
            }

            Detail {
              visible: aws.profiles.length > 0
              Layout.fillWidth: true
              Layout.topMargin: 8
              wrapMode: Text.Wrap
              text: "Enter logs in through the browser; the result arrives as a notification · Esc closes"
            }
          }
        }
      }
    }
  }
}
