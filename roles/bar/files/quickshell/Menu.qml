import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
  id: menu

  required property var theme
  required property font font
  required property var compositor
  required property var launcher
  property bool open: false
  property string page: "root"
  property string query: ""

  readonly property var pages: ({
    root: {
      title: "Go…",
      items: [
        { icon: "", label: "Apps", run: () => menu.launcher.show("") },
        { icon: "", label: "Keybindings", run: () => menu.launcher.show("?") },
        { icon: "", label: "System", page: "system" },
      ],
    },
    system: {
      title: "System",
      items: [
        { icon: "", label: "Lock", run: () => menu.compositor.lock() },
        { icon: "", label: "Suspend", command: "systemctl suspend" },
        { icon: "", label: "Log out", run: () => menu.compositor.exit() },
        { icon: "", label: "Reboot", command: "systemctl reboot" },
        { icon: "", label: "Shut down", command: "systemctl poweroff" },
      ],
    },
  })
  readonly property var current: pages[page]
  readonly property var everything: [].concat(...Object.keys(pages).map(key => pages[key].items.map(item =>
    Object.assign({}, item, { label: key === "root" ? item.label : pages[key].title + " › " + item.label }))))
  readonly property string words: query.trim().toLowerCase()
  readonly property var apps: DesktopEntries.applications.values
    .filter(app => !app.noDisplay && [app.name, app.genericName, ...(app.keywords ?? [])]
      .some(text => (text ?? "").toLowerCase().includes(words)))
    .sort((a, b) => a.name.localeCompare(b.name))
    .map(app => ({ app: app, label: app.name }))
  readonly property var shown: words
    ? everything.filter(item => item.label.toLowerCase().includes(words)).concat(apps)
    : current.items

  function show() {
    page = "root"
    query = ""
    open = true
  }

  function goTo(name) {
    page = name
    query = ""
  }

  function activate(item) {
    if (!item) return
    if (item.page) {
      goTo(item.page)
      return
    }
    open = false
    if (item.app) item.app.execute()
    else if (item.run) item.run()
    else Quickshell.execDetached(["sh", "-c", item.command])
  }

  IpcHandler {
    target: "menu"

    function toggle(): void {
      menu.open ? menu.open = false : menu.show()
    }
  }

  LazyLoader {
    active: menu.open

    PanelWindow {
      screen: Quickshell.screens.find(s => s.name === menu.compositor.focusedScreen) ?? null
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "menu"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      MouseArea {
        anchors.fill: parent
        onClicked: menu.open = false
      }

      Rectangle {
        id: box
        anchors {
          top: parent.top
          topMargin: 200
          horizontalCenter: parent.horizontalCenter
        }
        width: 330
        height: 140 + Math.min(Math.max(menu.shown.length, 1), 9) * 52
        clip: true
        Behavior on height {
          NumberAnimation {
            duration: 120
            easing.type: Easing.OutCubic
          }
        }
        color: menu.theme.background
        border.color: menu.theme.accent
        border.width: 2
        radius: 10

        MouseArea {
          anchors.fill: parent
        }

        Text {
          id: title
          anchors {
            top: parent.top
            left: parent.left
            topMargin: 22
            leftMargin: 22
          }
          color: menu.theme.foreground
          opacity: 0.6
          font: menu.font
          text: menu.current.title
        }

        Rectangle {
          id: searchBox
          anchors {
            top: title.bottom
            left: parent.left
            right: parent.right
            topMargin: 14
            leftMargin: 20
            rightMargin: 20
          }
          height: 40
          radius: 6
          color: menu.theme.lighterBackground

          TextInput {
            id: search
            anchors {
              fill: parent
              leftMargin: 12
              rightMargin: 12
            }
            verticalAlignment: TextInput.AlignVCenter
            color: menu.theme.foreground
            selectionColor: menu.theme.accent
            font: menu.font
            focus: true
            onTextChanged: menu.query = text
            Keys.onEscapePressed: menu.open = false
            Keys.onReturnPressed: menu.activate(menu.shown[list.currentIndex])
            Keys.onEnterPressed: menu.activate(menu.shown[list.currentIndex])
            Keys.onUpPressed: list.decrementCurrentIndex()
            Keys.onDownPressed: list.incrementCurrentIndex()
            Keys.onTabPressed: list.incrementCurrentIndex()
            Keys.onBacktabPressed: list.decrementCurrentIndex()
            Keys.onPressed: event => {
              if (search.text) return
              if (event.key === Qt.Key_J) list.incrementCurrentIndex()
              else if (event.key === Qt.Key_K) list.decrementCurrentIndex()
              else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) menu.activate(menu.shown[list.currentIndex])
              else if (event.key === Qt.Key_Left || event.key === Qt.Key_H || event.key === Qt.Key_Backspace) menu.goTo("root")
              else return
              event.accepted = true
            }

            Connections {
              target: menu
              function onQueryChanged() {
                if (search.text !== menu.query) search.text = menu.query
              }
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              visible: !search.text
              color: menu.theme.foreground
              opacity: 0.5
              font: menu.font
              text: "Search the menu and apps…"
            }
          }
        }

        Text {
          anchors {
            top: searchBox.bottom
            left: parent.left
            topMargin: 30
            leftMargin: 36
          }
          visible: list.count === 0
          color: menu.theme.foreground
          opacity: 0.5
          font: menu.font
          text: "Nothing matches"
        }

        ListView {
          id: list
          anchors {
            top: searchBox.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            topMargin: 16
            leftMargin: 20
            rightMargin: 20
            bottomMargin: 16
          }
          interactive: false
          clip: true
          model: menu.shown
          onModelChanged: currentIndex = 0
          highlightMoveDuration: 0
          highlight: Rectangle {
            color: menu.theme.lighterBackground
            border.color: menu.theme.accent
            border.width: 1
            radius: 6
          }

          delegate: Item {
            required property var modelData
            required property int index

            width: list.width
            height: 52

            Text {
              id: glyph
              anchors {
                left: parent.left
                leftMargin: 16
                verticalCenter: parent.verticalCenter
              }
              width: 22
              horizontalAlignment: Text.AlignHCenter
              color: list.currentIndex === index ? menu.theme.accent : menu.theme.foreground
              font.family: "Font Awesome 7 Free"
              font.weight: Font.Black
              font.pixelSize: 15
              text: modelData.icon ?? ""
            }

            Image {
              anchors.centerIn: glyph
              visible: !!modelData.app
              width: 22
              height: 22
              sourceSize.width: 44
              sourceSize.height: 44
              source: !modelData.app ? ""
                : modelData.app.icon.startsWith("/") ? "file://" + modelData.app.icon
                : Quickshell.iconPath(modelData.app.icon, "application-x-executable")
            }

            Text {
              anchors {
                left: glyph.right
                leftMargin: 16
                verticalCenter: parent.verticalCenter
              }
              color: list.currentIndex === index ? menu.theme.accent : menu.theme.foreground
              font: menu.font
              text: modelData.label
            }

            Text {
              anchors {
                right: parent.right
                rightMargin: 16
                verticalCenter: parent.verticalCenter
              }
              visible: !!modelData.page
              color: menu.theme.foreground
              opacity: 0.5
              font: menu.font
              text: "›"
            }

            MouseArea {
              cursorShape: Qt.PointingHandCursor
              anchors.fill: parent
              hoverEnabled: true
              onEntered: list.currentIndex = index
              onClicked: menu.activate(modelData)
            }
          }
        }
      }
    }
  }
}
