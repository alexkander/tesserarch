import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
  id: services

  required property var theme
  required property font font
  required property var compositor
  property bool open: false
  property bool loaded: false
  property bool available: true
  property var entries: []
  property string selected: ""
  property string message: ""
  property string busy: ""
  property string busyVerb: ""
  property string busyText: ""
  property bool cancelling: false
  property var queue: []

  readonly property string command: Quickshell.env("HOME") + "/.local/bin/tess"
  readonly property var added: entries.filter(e => e.added)
  readonly property var predefined: entries.filter(e => !e.added)
  readonly property var items: entries.map(e => e.name)
  readonly property var current: entries.find(e => e.name === selected) ?? null

  function toggle() {
    open = !open
    if (open) {
      message = ""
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

  function webPage(entry) {
    return (entry?.urls ?? []).find(url => url.startsWith("http://") || url.startsWith("https://")) ?? ""
  }

  readonly property var labels: ({ add: "Adding…", up: "Starting…", down: "Stopping…" })
  readonly property var queuedLabels: ({ add: "Queued to add", up: "Queued to start", down: "Queued to stop" })

  function enqueue(verb, name) {
    queue = queue.concat([{ verb: verb, name: name }])
    next()
  }

  function next() {
    if (busy || !queue.length) return
    const job = queue[0]
    queue = queue.slice(1)
    message = ""
    busy = job.name
    busyVerb = job.verb
    busyText = labels[job.verb]
    runner.command = [command, "services", job.verb, job.name]
    runner.running = true
  }

  function queued(name) {
    return queue.find(job => job.name === name) ?? null
  }

  function choose() {
    const entry = current
    if (!entry) return
    if (busy === entry.name) {
      if (busyVerb !== "up" || cancelling) return
      cancelling = true
      busyText = "Cancelling…"
      runner.running = false
    } else if (queued(entry.name)) {
      queue = queue.filter(job => job.name !== entry.name)
    } else if (!entry.added) {
      enqueue("add", entry.name)
    } else {
      enqueue(entry.state === "stopped" ? "up" : "down", entry.name)
    }
  }

  function openPage() {
    if (!current?.added || !webPage(current)) return
    open = false
    Quickshell.execDetached([command, "services", "open", current.name])
  }

  function stateText(entry) {
    if (busy === entry.name) return busyText
    if (queued(entry.name)) return queuedLabels[queued(entry.name).verb]
    if (!entry.added) return "Not added"
    if (entry.state === "running") return "Running"
    if (entry.state === "partly") return "Partly running"
    return "Stopped"
  }

  function stateColour(entry) {
    if (busy === entry.name || queued(entry.name)) return theme.yellow
    if (entry.state === "running") return theme.accent
    if (entry.state === "partly") return theme.yellow
    return theme.foreground
  }

  onItemsChanged: if (!items.includes(selected)) selected = items[0] ?? ""

  IpcHandler {
    target: "services"

    function toggle(): void {
      services.toggle()
    }
  }

  Process {
    id: lister
    command: [services.command, "services", "list", "--json"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          services.entries = JSON.parse(text)
          services.available = true
        } catch (e) {
          services.entries = []
          services.available = false
        }
        services.loaded = true
      }
    }
    stderr: StdioCollector {
      // tess answers with its usage when the docker module, and with it tess services, is not installed.
      onStreamFinished: if (text.trim() && !text.startsWith("usage: tess ")) services.message = text.trim().split("\n").pop()
    }
  }

  Process {
    id: runner
    stderr: StdioCollector {
      id: runnerErrors
    }
    onExited: code => {
      const name = services.busy
      if (services.cancelling) {
        services.cancelling = false
        services.busy = ""
        // An interrupted up leaves its containers half started, so it is taken down.
        services.queue = [{ verb: "down", name: name }].concat(services.queue)
      } else {
        if (code !== 0) services.message = name + ": " + (runnerErrors.text.trim().split("\n").pop() || "it failed.")
        services.busy = ""
      }
      Qt.callLater(services.next)
      services.reload()
    }
  }

  Timer {
    interval: 5000
    repeat: true
    running: services.open && !services.busy
    onTriggered: services.reload()
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: services.theme.foreground
    font.family: services.font.family
    font.pixelSize: services.font.pixelSize
    elide: Text.ElideRight
  }

  component Detail: Label {
    opacity: 0.6
    font.pixelSize: services.font.pixelSize - 2
  }

  component Heading: Label {
    Layout.topMargin: 8
    font.bold: true
  }

  component ServiceRow: Rectangle {
    id: row
    required property var modelData
    readonly property bool current: services.selected === modelData.name
    readonly property bool running: modelData.state !== "stopped"

    onCurrentChanged: if (current) {
      const top = mapToItem(view.contentItem, 0, 0).y
      if (top < view.contentY) view.contentY = top
      else if (top + height > view.contentY + view.height) view.contentY = top + height - view.height
    }
    Layout.fillWidth: true
    implicitHeight: 54
    radius: 6
    color: current ? services.theme.lighterBackground : "transparent"
    border.color: running ? Qt.alpha(services.theme.accent, 0.5) : "transparent"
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
        color: row.running ? services.theme.accent : services.theme.foreground
        text: row.modelData.name + (row.modelData.kind === "own" ? "  (yours)" : "")
      }

      Detail {
        width: parent.width
        text: row.modelData.added ? row.modelData.urls.join("  ") || row.modelData.description : row.modelData.description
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
      color: services.stateColour(row.modelData)
      text: services.stateText(row.modelData)
    }

    MouseArea {
      cursorShape: Qt.PointingHandCursor
      anchors.fill: parent
      hoverEnabled: true
      onEntered: services.selected = row.modelData.name
      onClicked: {
        services.selected = row.modelData.name
        services.choose()
      }
    }
  }

  LazyLoader {
    active: services.open

    PanelWindow {
      id: window

      screen: Quickshell.screens.find(s => s.name === services.compositor.focusedScreen) ?? null
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "services"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      MouseArea {
        anchors.fill: parent
        onClicked: services.open = false
      }

      Rectangle {
        anchors {
          right: parent.right
          bottom: parent.bottom
          rightMargin: 8
          bottomMargin: 34
        }
        width: 480
        height: Math.min(content.implicitHeight + 40, window.height * 0.85)
        color: services.theme.background
        border.color: services.theme.accent
        border.width: 2
        radius: 10
        focus: true

        MouseArea {
          anchors.fill: parent
        }

        Keys.onEscapePressed: services.toggle()
        Keys.onPressed: event => {
          if (event.key === Qt.Key_Down || event.key === Qt.Key_J || event.key === Qt.Key_Tab) services.move(1)
          else if (event.key === Qt.Key_Up || event.key === Qt.Key_K || event.key === Qt.Key_Backtab) services.move(-1)
          else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) services.choose()
          else if (event.key === Qt.Key_O) services.openPage()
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
              Layout.bottomMargin: 4
              font.bold: true
              text: "Local services"
            }

            Label {
              visible: services.loaded && !services.available
              Layout.fillWidth: true
              wrapMode: Text.Wrap
              opacity: 0.6
              text: "Local services come with the docker module. Enable it in a terminal with: tess module enable docker"
            }

            Heading {
              visible: services.added.length > 0
              text: "Added"
            }

            Repeater {
              model: services.added
              ServiceRow {}
            }

            Heading {
              visible: services.predefined.length > 0
              text: "Predefined, not added"
            }

            Repeater {
              model: services.predefined
              ServiceRow {}
            }

            Label {
              visible: !!services.message
              Layout.fillWidth: true
              Layout.topMargin: 8
              wrapMode: Text.Wrap
              color: services.theme.red
              text: services.message
            }

            Detail {
              visible: services.entries.length > 0
              Layout.fillWidth: true
              Layout.topMargin: 8
              wrapMode: Text.Wrap
              text: !services.current ? "Esc closes"
                  : services.busy === services.current.name ? (services.busyVerb === "up" && !services.cancelling ? "Enter cancels the start" : "Wait for it to finish") + " · Esc closes"
                  : services.queued(services.current.name) ? "Enter takes it out of the queue · Esc closes"
                  : (!services.current.added ? "Enter adds it"
                     : services.current.state === "stopped" ? "Enter starts it" : "Enter stops it")
                    + (services.busy ? ", after what is running" : "")
                    + (services.current.added && services.webPage(services.current) ? " · o opens its page" : "") + " · Esc closes"
            }
          }
        }
      }
    }
  }
}
