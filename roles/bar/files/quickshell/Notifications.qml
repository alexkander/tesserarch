import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Wayland

Scope {
  id: notifications

  required property var theme
  required property font font
  required property var compositor
  property bool open: false
  property bool quiet: false
  property var history: []
  property var popups: []
  property var live: ({})
  property int unread: 0
  property bool storeReady: false
  property string selected: ""

  readonly property var items: ["quiet", ...history.map(e => e.key), ...(history.length ? ["clear"] : [])]

  readonly property int keep: 200
  readonly property string iconFont: "Font Awesome 7 Free"
  readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/quickshell"

  function toggle() {
    open = !open
    if (open) {
      compositor.refreshBindings()
      unread = 0
      selected = history[0]?.key ?? "quiet"
    }
  }

  function move(step) {
    const index = items.indexOf(selected)
    selected = items[index < 0 ? 0 : (index + step + items.length) % items.length]
  }

  function choose() {
    if (selected === "quiet") toggleQuiet()
    else if (selected === "clear") {
      clear()
      selected = "quiet"
    } else {
      const entry = history.find(e => e.key === selected)
      if (entry) activate(entry)
    }
  }

  function removeSelected() {
    const index = history.findIndex(e => e.key === selected)
    if (index < 0) return
    remove(selected)
    selected = history[Math.min(index, history.length - 1)]?.key ?? "quiet"
  }

  function toggleQuiet() {
    quiet = !quiet
    if (quiet) popups = []
    save()
  }

  function receive(n) {
    n.tracked = true
    const entry = {
      key: `${Date.now()}-${n.id}`,
      app: n.appName || "",
      icon: n.appIcon || "",
      image: n.image || "",
      summary: n.summary || "",
      body: n.body || "",
      critical: n.urgency === NotificationUrgency.Critical,
      time: Date.now(),
      timeout: n.expireTimeout,
    }
    live[entry.key] = n
    n.closed.connect(() => delete notifications.live[entry.key])
    history = [entry, ...history].slice(0, keep)
    if (!open) unread++
    if (!quiet || entry.critical) popups = [entry, ...popups].slice(0, 4)
    save()
  }

  function hide(key) {
    popups = popups.filter(e => e.key !== key)
  }

  function remove(key) {
    hide(key)
    history = history.filter(e => e.key !== key)
    live[key]?.dismiss()
    save()
  }

  function clear() {
    for (const key in live) live[key].dismiss()
    popups = []
    history = []
    unread = 0
    save()
  }

  function activate(entry) {
    const n = live[entry.key]
    const action = n?.actions.find(a => a.identifier === "default")
    if (action) action.invoke()
    hide(entry.key)
  }

  function save() {
    if (storeReady) store.setText(JSON.stringify({ quiet, unread, history }))
  }

  function load(text) {
    try {
      const saved = JSON.parse(text)
      quiet = !!saved.quiet
      unread = saved.unread ?? 0
      history = saved.history ?? []
    } catch (e) {
    }
  }

  function when(time) {
    const date = new Date(time)
    return Qt.formatDateTime(date, date.toDateString() === new Date().toDateString() ? "HH:mm" : "dd MMM HH:mm")
  }

  function keysOf(description) {
    return compositor.bindings.find(binding => binding.description === description)?.keys ?? ""
  }

  NotificationServer {
    keepOnReload: false
    imageSupported: true
    actionsSupported: true
    bodyMarkupSupported: false
    persistenceSupported: true
    onNotification: n => notifications.receive(n)
  }

  IpcHandler {
    target: "notifications"

    function toggle(): void {
      notifications.toggle()
    }

    function toggleQuiet(): void {
      notifications.toggleQuiet()
    }
  }

  Process {
    running: true
    command: ["sh", "-c", "umask 077 && mkdir -p \"$1\" && touch \"$1/notifications.json\"", "sh", notifications.stateDir]
    onExited: code => notifications.storeReady = code === 0
  }

  FileView {
    id: store
    path: notifications.storeReady ? notifications.stateDir + "/notifications.json" : ""
    atomicWrites: true
    printErrors: false
    onLoaded: notifications.load(text())
  }

  component Glyph: Text {
    color: notifications.theme.foreground
    font.family: notifications.iconFont
    font.weight: Font.Black
    font.pixelSize: 14
  }

  component Label: Text {
    color: notifications.theme.foreground
    font.family: notifications.font.family
    font.pixelSize: notifications.font.pixelSize
    elide: Text.ElideRight
  }

  component Card: Rectangle {
    id: card
    required property var entry
    property bool inHistory: false
    readonly property var notification: notifications.live[entry.key] ?? null
    property alias hovered: cardMouse.containsMouse
    readonly property bool current: inHistory && notifications.selected === entry.key

    implicitHeight: layout.implicitHeight + 24
    radius: 8
    color: inHistory ? (current ? notifications.theme.lighterBackground : "transparent") : notifications.theme.background
    border.color: entry.critical ? notifications.theme.red : inHistory ? "transparent" : notifications.theme.accent
    border.width: inHistory && !entry.critical ? 0 : 2

    MouseArea {
      cursorShape: Qt.PointingHandCursor
      id: cardMouse
      anchors.fill: parent
      hoverEnabled: true
      onEntered: if (card.inHistory) notifications.selected = card.entry.key
      onClicked: notifications.activate(card.entry)
    }

    RowLayout {
      id: layout
      anchors {
        left: parent.left
        right: parent.right
        top: parent.top
        margins: 12
      }
      spacing: 12

      Image {
        Layout.alignment: Qt.AlignTop
        Layout.preferredWidth: 36
        Layout.preferredHeight: 36
        visible: status === Image.Ready
        sourceSize.width: 72
        sourceSize.height: 72
        fillMode: Image.PreserveAspectFit
        source: card.entry.image || (card.entry.icon ? Quickshell.iconPath(card.entry.icon, true) : "")
      }

      ColumnLayout {
        Layout.fillWidth: true
        spacing: 3

        RowLayout {
          Layout.fillWidth: true

          Label {
            Layout.fillWidth: true
            opacity: 0.6
            font.pixelSize: notifications.font.pixelSize - 2
            text: card.entry.app
          }

          Label {
            opacity: 0.6
            font.pixelSize: notifications.font.pixelSize - 2
            text: notifications.when(card.entry.time)
          }

          Glyph {
            opacity: closeMouse.containsMouse ? 1 : 0.5
            font.pixelSize: 12
            text: "\uf00d"

            MouseArea {
              cursorShape: Qt.PointingHandCursor
              id: closeMouse
              anchors.fill: parent
              anchors.margins: -6
              hoverEnabled: true
              onClicked: card.inHistory ? notifications.remove(card.entry.key) : notifications.hide(card.entry.key)
            }
          }
        }

        Label {
          Layout.fillWidth: true
          font.bold: true
          wrapMode: Text.Wrap
          maximumLineCount: 2
          text: card.entry.summary
        }

        Label {
          Layout.fillWidth: true
          visible: !!card.entry.body
          wrapMode: Text.Wrap
          maximumLineCount: card.inHistory ? 3 : 5
          textFormat: Text.PlainText
          opacity: 0.85
          text: card.entry.body
        }

        Flow {
          Layout.fillWidth: true
          Layout.topMargin: 4
          spacing: 6
          visible: (card.notification?.actions.filter(a => a.identifier !== "default").length ?? 0) > 0

          Repeater {
            model: card.notification?.actions.filter(a => a.identifier !== "default") ?? []

            Rectangle {
              required property var modelData
              implicitWidth: actionLabel.implicitWidth + 20
              implicitHeight: 28
              radius: 6
              color: actionMouse.containsMouse ? notifications.theme.lighterBackground : "transparent"
              border.color: notifications.theme.lighterBackground

              Label {
                id: actionLabel
                anchors.centerIn: parent
                text: modelData.text
              }

              MouseArea {
                cursorShape: Qt.PointingHandCursor
                id: actionMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: {
                  modelData.invoke()
                  notifications.hide(card.entry.key)
                }
              }
            }
          }
        }
      }
    }
  }

  Variants {
    model: notifications.popups.length > 0 ? [Quickshell.screens.find(s => s.name === notifications.compositor.focusedScreen) ?? Quickshell.screens[0]] : []

    PanelWindow {
      required property var modelData

      screen: modelData
      anchors {
        top: true
        right: true
      }
      margins {
        top: 8
        right: 8
      }
      implicitWidth: 380
      implicitHeight: popupColumn.implicitHeight
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "notifications"
      WlrLayershell.layer: WlrLayer.Overlay

      ColumnLayout {
        id: popupColumn
        width: parent.width
        spacing: 8

        Repeater {
          model: notifications.popups

          Card {
            id: popup
            required property var modelData
            entry: modelData
            Layout.fillWidth: true

            Timer {
              running: !popup.entry.critical && !popup.hovered
              interval: popup.entry.timeout > 0 ? popup.entry.timeout : 6000
              onTriggered: notifications.hide(popup.entry.key)
            }
          }
        }
      }
    }
  }

  LazyLoader {
    active: notifications.open

    PanelWindow {
      screen: Quickshell.screens.find(s => s.name === notifications.compositor.focusedScreen) ?? null
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "notification-history"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      MouseArea {
        anchors.fill: parent
        onClicked: notifications.open = false
      }

      Rectangle {
        anchors {
          right: parent.right
          bottom: parent.bottom
          rightMargin: 8
          bottomMargin: 34
        }
        width: 420
        height: Math.min(panelColumn.implicitHeight + 40, parent.height * 0.8)
        color: notifications.theme.background
        border.color: notifications.theme.accent
        border.width: 2
        radius: 10
        focus: true

        MouseArea {
          anchors.fill: parent
        }

        Keys.onEscapePressed: notifications.open = false
        Keys.onPressed: event => {
          if (event.key === Qt.Key_Down || event.key === Qt.Key_J || event.key === Qt.Key_Tab) notifications.move(1)
          else if (event.key === Qt.Key_Up || event.key === Qt.Key_K || event.key === Qt.Key_Backtab) notifications.move(-1)
          else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) notifications.choose()
          else if (event.key === Qt.Key_Delete || event.key === Qt.Key_X) notifications.removeSelected()
          else return
          event.accepted = true
        }

        ColumnLayout {
          id: panelColumn
          anchors {
            fill: parent
            margins: 20
          }
          spacing: 12

          Label {
            Layout.fillWidth: true
            font.bold: true
            text: "Notifications"
          }

          RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Item {
              Layout.fillWidth: true
            }

            Label {
              opacity: 0.7
              text: "Do not disturb"
            }

            Label {
              opacity: 0.45
              font.pixelSize: notifications.font.pixelSize - 2
              text: notifications.keysOf("Toggle do not disturb")
            }

            Rectangle {
              implicitWidth: 44
              implicitHeight: 24
              radius: 12
              color: notifications.quiet ? notifications.theme.accent : notifications.theme.lighterBackground
              border.color: notifications.theme.foreground
              border.width: notifications.selected === "quiet" ? 2 : 0

              Rectangle {
                x: notifications.quiet ? parent.width - width - 3 : 3
                anchors.verticalCenter: parent.verticalCenter
                width: 18
                height: 18
                radius: 9
                color: notifications.theme.background
              }

              MouseArea {
                cursorShape: Qt.PointingHandCursor
                anchors.fill: parent
                hoverEnabled: true
                onEntered: notifications.selected = "quiet"
                onClicked: notifications.toggleQuiet()
              }
            }
          }

          Label {
            visible: notifications.history.length === 0
            Layout.fillWidth: true
            Layout.topMargin: 12
            Layout.bottomMargin: 12
            horizontalAlignment: Text.AlignHCenter
            opacity: 0.5
            text: "No notifications"
          }

          Flickable {
            id: historyView
            visible: notifications.history.length > 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: list.implicitHeight
            contentHeight: list.implicitHeight
            clip: true

            ColumnLayout {
              id: list
              width: parent.width
              spacing: 4

              Repeater {
                model: notifications.history

                Card {
                  required property var modelData
                  entry: modelData
                  inHistory: true
                  Layout.fillWidth: true
                  onCurrentChanged: if (current) {
                    if (y < historyView.contentY) historyView.contentY = y
                    else if (y + height > historyView.contentY + historyView.height) historyView.contentY = y + height - historyView.height
                  }
                }
              }
            }
          }

          Label {
            visible: notifications.history.length > 0
            Layout.alignment: Qt.AlignRight
            opacity: notifications.selected === "clear" ? 1 : 0.6
            color: notifications.selected === "clear" ? notifications.theme.accent : notifications.theme.foreground
            font.underline: notifications.selected === "clear"
            text: "Clear all"

            MouseArea {
              cursorShape: Qt.PointingHandCursor
              anchors.fill: parent
              hoverEnabled: true
              onEntered: notifications.selected = "clear"
              onClicked: notifications.clear()
            }
          }
        }
      }
    }
  }
}
