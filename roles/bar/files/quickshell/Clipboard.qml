import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
  id: clipboard

  required property var theme
  required property font font
  required property var compositor
  property bool open: false
  property var history: []
  property bool storeReady: false
  property string query: ""
  property int selected: 0
  property bool confirmClear: false

  readonly property int keep: 300
  readonly property string tess: Quickshell.env("HOME") + "/.local/bin/tess"
  readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/quickshell"
  readonly property var shown: {
    const needle = query.trim().toLowerCase()
    return history.filter(e => !needle || (e.type === "text" ? e.text.toLowerCase().includes(needle) : "image".includes(needle)))
  }

  function toggle() {
    open = !open
    if (open) {
      query = ""
      selected = 0
      confirmClear = false
    }
  }

  function key(entry) {
    return entry.type === "image" ? "image:" + entry.path : "text:" + entry.text
  }

  function receive(entry) {
    const k = key(entry)
    history = [entry, ...history.filter(e => key(e) !== k)].slice(0, keep)
    save()
  }

  function move(step) {
    if (shown.length) selected = (selected + step + shown.length) % shown.length
  }

  function choose(copyOnly) {
    const entry = shown[selected]
    if (!entry) return
    open = false
    const args = [tess, "clipboard", "copy", entry.type]
    if (entry.type === "image") args.push(entry.mime, entry.path)
    paster.paste = !copyOnly
    paster.input = entry.type === "text" ? entry.text : ""
    paster.stdinEnabled = entry.type === "text"
    paster.command = args
    paster.running = true
  }

  function removeSelected() {
    const entry = shown[selected]
    if (!entry) return
    history = history.filter(e => e !== entry)
    forgetImages([entry])
    selected = Math.min(selected, shown.length - 1)
    save()
  }

  function clear() {
    if (!confirmClear) {
      confirmClear = true
      confirmTimer.restart()
      return
    }
    const old = history
    history = []
    forgetImages(old)
    confirmClear = false
    save()
  }

  function forgetImages(entries) {
    const kept = new Set(history.filter(e => e.type === "image").map(e => e.path))
    const gone = entries.filter(e => e.type === "image" && !kept.has(e.path)).map(e => e.path)
    if (gone.length) Quickshell.execDetached(["rm", "-f", "--", ...gone])
  }

  function save() {
    if (storeReady) store.setText(JSON.stringify(history))
  }

  function when(time) {
    const date = new Date(time)
    return Qt.formatDateTime(date, date.toDateString() === new Date().toDateString() ? "HH:mm" : "dd MMM HH:mm")
  }

  onQueryChanged: selected = 0

  IpcHandler {
    target: "clipboard"

    function toggle(): void {
      clipboard.toggle()
    }
  }

  Process {
    running: true
    command: ["sh", "-c", "umask 077 && mkdir -p \"$1\" && touch \"$1/clipboard.json\"", "sh", clipboard.stateDir]
    onExited: code => clipboard.storeReady = code === 0
  }

  FileView {
    id: store
    path: clipboard.storeReady ? clipboard.stateDir + "/clipboard.json" : ""
    atomicWrites: true
    printErrors: false
    onLoaded: {
      try {
        const saved = JSON.parse(text())
        if (Array.isArray(saved)) clipboard.history = [...clipboard.history, ...saved].slice(0, clipboard.keep)
      } catch (e) {
      }
      watcher.running = true
    }
    onLoadFailed: watcher.running = true
  }

  Process {
    id: watcher
    command: ["wl-paste", "--watch", clipboard.tess, "clipboard", "capture"]
    onExited: restart.start()
    stdout: SplitParser {
      onRead: line => {
        try {
          clipboard.receive(JSON.parse(line))
        } catch (e) {
        }
      }
    }
  }

  Timer {
    id: restart
    interval: 2000
    onTriggered: watcher.running = true
  }

  Timer {
    id: confirmTimer
    interval: 3000
    onTriggered: clipboard.confirmClear = false
  }

  Process {
    id: paster
    property string input: ""
    property bool paste: false
    onExited: code => {
      if (code === 0 && paste) clipboard.compositor.paste()
    }
    onStarted: {
      if (stdinEnabled) {
        write(input)
        stdinEnabled = false
      }
    }
  }

  LazyLoader {
    active: clipboard.open

    PanelWindow {
      screen: Quickshell.screens.find(s => s.name === clipboard.compositor.focusedScreen) ?? null
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "clipboard"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      MouseArea {
        anchors.fill: parent
        onClicked: clipboard.open = false
      }

      Rectangle {
        anchors.centerIn: parent
        width: 640
        height: Math.min(content.implicitHeight + 40, parent.height * 0.75)
        color: clipboard.theme.background
        border.color: clipboard.theme.accent
        border.width: 2
        radius: 10

        MouseArea {
          anchors.fill: parent
        }

        ColumnLayout {
          id: content
          anchors {
            fill: parent
            margins: 20
          }
          spacing: 12

          Text {
            Layout.fillWidth: true
            color: clipboard.theme.foreground
            font.family: clipboard.font.family
            font.pixelSize: clipboard.font.pixelSize
            font.bold: true
            text: "Clipboard"
          }

          Rectangle {
            Layout.fillWidth: true
            implicitHeight: 34
            radius: 6
            color: clipboard.theme.lighterBackground

            TextInput {
              id: search
              anchors {
                fill: parent
                leftMargin: 10
                rightMargin: 10
              }
              verticalAlignment: TextInput.AlignVCenter
              color: clipboard.theme.foreground
              font: clipboard.font
              focus: true
              text: clipboard.query
              onTextChanged: clipboard.query = text
              Keys.onEscapePressed: clipboard.open = false
              Keys.onPressed: event => {
                const shift = event.modifiers & Qt.ShiftModifier
                const ctrl = event.modifiers & Qt.ControlModifier
                if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab) clipboard.move(1)
                else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) clipboard.move(-1)
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) clipboard.choose(shift)
                else if (event.key === Qt.Key_Delete && ctrl && shift) clipboard.clear()
                else if (event.key === Qt.Key_Delete && shift) clipboard.removeSelected()
                else return
                event.accepted = true
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: !search.text
                color: clipboard.theme.foreground
                opacity: 0.5
                font: clipboard.font
                text: "Search"
              }
            }
          }

          Text {
            visible: clipboard.shown.length === 0
            Layout.fillWidth: true
            Layout.topMargin: 12
            Layout.bottomMargin: 12
            horizontalAlignment: Text.AlignHCenter
            color: clipboard.theme.foreground
            opacity: 0.5
            font: clipboard.font
            text: clipboard.history.length ? "Nothing matches" : "Nothing copied yet"
          }

          ListView {
            id: list
            visible: clipboard.shown.length > 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: contentHeight
            clip: true
            spacing: 2
            model: clipboard.shown
            currentIndex: clipboard.selected
            highlightMoveDuration: 0
            boundsBehavior: Flickable.StopAtBounds

            delegate: Rectangle {
              id: row
              required property var modelData
              required property int index
              readonly property bool image: modelData.type === "image"

              width: list.width
              implicitHeight: (image ? preview.height : body.implicitHeight) + 20
              radius: 6
              color: clipboard.selected === index ? clipboard.theme.lighterBackground : "transparent"

              Image {
                id: preview
                visible: row.image
                anchors {
                  left: parent.left
                  leftMargin: 12
                  verticalCenter: parent.verticalCenter
                }
                height: row.image ? 72 : 0
                width: Math.min(implicitWidth * height / Math.max(implicitHeight, 1), parent.width - 120)
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                sourceSize.height: 144
                source: row.image ? "file://" + row.modelData.path : ""
              }

              Text {
                id: body
                visible: !row.image
                anchors {
                  left: parent.left
                  right: stamp.left
                  leftMargin: 12
                  rightMargin: 12
                  verticalCenter: parent.verticalCenter
                }
                color: clipboard.theme.foreground
                font: clipboard.font
                textFormat: Text.PlainText
                wrapMode: Text.WrapAnywhere
                maximumLineCount: 3
                elide: Text.ElideRight
                text: row.image ? "" : row.modelData.text.slice(0, 1000)
              }

              Text {
                id: stamp
                anchors {
                  right: parent.right
                  rightMargin: 12
                  verticalCenter: parent.verticalCenter
                }
                color: clipboard.theme.foreground
                opacity: 0.5
                font.family: clipboard.font.family
                font.pixelSize: clipboard.font.pixelSize - 2
                text: clipboard.when(row.modelData.time)
              }

              MouseArea {
                cursorShape: Qt.PointingHandCursor
                anchors.fill: parent
                hoverEnabled: true
                onEntered: clipboard.selected = row.index
                onClicked: clipboard.choose(false)
              }
            }
          }

          Text {
            Layout.fillWidth: true
            color: clipboard.confirmClear ? clipboard.theme.red : clipboard.theme.foreground
            opacity: clipboard.confirmClear ? 1 : 0.5
            font.family: clipboard.font.family
            font.pixelSize: clipboard.font.pixelSize - 2
            wrapMode: Text.Wrap
            text: clipboard.confirmClear ? "Press Ctrl + Shift + Delete again to clear the whole history"
              : "Enter pastes · Shift + Enter copies · Shift + Delete removes · Ctrl + Shift + Delete clears all"
          }
        }
      }
    }
  }
}
