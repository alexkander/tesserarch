import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
  id: weather

  required property var theme
  required property font font
  required property var compositor
  property bool open: false
  property var report: null
  property date updated
  property string message: ""
  property string selected: "location"
  property bool searching: false
  property string query: ""
  property string searchedFor: ""
  property var results: []
  property int pick: 0

  readonly property string command: Quickshell.env("HOME") + "/.local/bin/tess"
  readonly property var actions: ["location", "refresh"]
  readonly property bool fromZone: report?.location?.source === "zone"
  readonly property var options: (report && !fromZone ? [{ zone: true, name: "Use the time zone's city", detail: "" }] : []).concat(results)

  function toggle() {
    open = !open
    if (open) {
      searching = false
      selected = "location"
      refresh()
    }
  }

  function refresh() {
    if (!reporter.running) reporter.running = true
  }

  function move(step) {
    const index = actions.indexOf(selected)
    selected = actions[(index + step + actions.length) % actions.length]
  }

  function act() {
    if (selected === "refresh") refresh()
    else startSearch()
  }

  function startSearch() {
    query = ""
    results = []
    pick = 0
    message = ""
    searching = true
  }

  function search() {
    const text = query.trim()
    if (text.length < 2) {
      results = []
      return
    }
    if (searcher.running) return
    searchedFor = text
    searcher.command = [command, "weather", "search", text, "--json"]
    searcher.running = true
  }

  function choose() {
    const option = options[pick]
    if (!option || setter.running) return
    setter.command = option.zone
      ? [command, "weather", "location", "clear"]
      : [command, "weather", "location", "set", option.name, String(option.latitude), String(option.longitude)]
    setter.running = true
  }

  function glyph(code, day) {
    if (code === 0) return day ? "\uf185" : "\uf186"
    if (code <= 2) return day ? "\uf6c4" : "\uf6c3"
    if (code === 3) return "\uf0c2"
    if (code <= 48) return "\uf75f"
    if (code >= 95) return "\uf76c"
    if ((code >= 71 && code <= 77) || code === 85 || code === 86) return "\uf2dc"
    if (code === 65 || code === 67 || code === 82) return "\uf740"
    return "\uf73d"
  }

  function degrees(value) {
    return value === null || value === undefined ? "—" : Math.round(value) + "°"
  }

  function millimetres(value) {
    return (value ?? 0).toFixed(1) + " mm"
  }

  function dayName(date, index) {
    if (index === 0) return "Today"
    return Qt.formatDate(new Date(date + "T12:00:00"), "ddd")
  }

  IpcHandler {
    target: "weather"

    function toggle(): void {
      weather.toggle()
    }
  }

  Timer {
    interval: 15 * 60 * 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: weather.refresh()
  }

  Timer {
    id: searchDelay
    interval: 350
    onTriggered: weather.search()
  }

  onQueryChanged: searchDelay.restart()

  Process {
    id: reporter
    command: [weather.command, "weather", "report", "--json"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          weather.report = JSON.parse(text)
          weather.updated = new Date()
          weather.message = ""
        } catch (e) {
        }
      }
    }
    stderr: StdioCollector {
      onStreamFinished: {
        if (text.startsWith("usage: tess ")) {
          weather.report = null
          weather.message = "Enable the weather module: tess module enable weather"
        } else if (text.trim()) weather.message = text.trim().split("\n").pop()
      }
    }
  }

  Process {
    id: searcher
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          weather.results = JSON.parse(text)
        } catch (e) {
          weather.results = []
        }
        weather.pick = 0
        if (weather.query.trim() !== weather.searchedFor) weather.search()
      }
    }
    stderr: StdioCollector {
      onStreamFinished: if (text.trim()) weather.message = text.trim().split("\n").pop()
    }
  }

  Process {
    id: setter
    onExited: code => {
      if (code === 0) {
        weather.searching = false
        weather.refresh()
      }
    }
    stderr: StdioCollector {
      onStreamFinished: if (text.trim()) weather.message = text.trim().split("\n").pop()
    }
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: weather.theme.foreground
    font.family: weather.font.family
    font.pixelSize: weather.font.pixelSize
    elide: Text.ElideRight
  }

  component Detail: Label {
    opacity: 0.6
    font.pixelSize: weather.font.pixelSize - 2
  }

  component Glyph: Text {
    textFormat: Text.PlainText
    color: weather.theme.foreground
    font.family: "Font Awesome 7 Free"
    font.weight: Font.Black
    font.pixelSize: 13
    horizontalAlignment: Text.AlignHCenter
  }

  LazyLoader {
    active: weather.open

    PanelWindow {
      screen: Quickshell.screens.find(s => s.name === weather.compositor.focusedScreen) ?? null
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "weather"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      MouseArea {
        anchors.fill: parent
        onClicked: weather.open = false
      }

      Connections {
        target: weather
        function onSearchingChanged() {
          if (weather.searching) input.forceActiveFocus()
          else panel.forceActiveFocus()
        }
      }

      Rectangle {
        id: panel
        anchors {
          right: parent.right
          bottom: parent.bottom
          rightMargin: 8
          bottomMargin: 34
        }
        width: 480
        height: Math.min(content.implicitHeight + 40, parent.height * 0.85)
        color: weather.theme.background
        border.color: weather.theme.accent
        border.width: 2
        radius: 10
        focus: true

        MouseArea {
          anchors.fill: parent
        }

        Keys.onEscapePressed: weather.toggle()
        Keys.onPressed: event => {
          if (event.key === Qt.Key_Down || event.key === Qt.Key_J || event.key === Qt.Key_Tab) weather.move(1)
          else if (event.key === Qt.Key_Up || event.key === Qt.Key_K || event.key === Qt.Key_Backtab) weather.move(-1)
          else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) weather.act()
          else if (event.key === Qt.Key_Slash) weather.startSearch()
          else if (event.key === Qt.Key_R) weather.refresh()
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
              text: "Weather"
            }

            Rectangle {
              visible: !weather.searching
              Layout.fillWidth: true
              implicitHeight: 40
              radius: 6
              color: weather.selected === "location" ? weather.theme.lighterBackground : "transparent"

              Glyph {
                id: marker
                anchors {
                  left: parent.left
                  leftMargin: 12
                  verticalCenter: parent.verticalCenter
                }
                width: 16
                color: weather.theme.accent
                text: "\uf3c5"
              }

              Label {
                anchors {
                  left: marker.right
                  leftMargin: 10
                  right: change.left
                  rightMargin: 8
                  verticalCenter: parent.verticalCenter
                }
                text: (weather.report?.location?.name ?? "Locating…") + (weather.fromZone ? "  (from the time zone)" : "")
              }

              Detail {
                id: change
                anchors {
                  right: parent.right
                  rightMargin: 12
                  verticalCenter: parent.verticalCenter
                }
                text: "Change"
              }

              MouseArea {
                cursorShape: Qt.PointingHandCursor
                anchors.fill: parent
                hoverEnabled: true
                onEntered: weather.selected = "location"
                onClicked: weather.startSearch()
              }
            }

            Rectangle {
              visible: weather.searching
              Layout.fillWidth: true
              implicitHeight: 40
              radius: 6
              color: weather.theme.lighterBackground
              border.color: weather.theme.accent
              border.width: 1

              TextInput {
                id: input
                anchors {
                  fill: parent
                  leftMargin: 12
                  rightMargin: 12
                }
                verticalAlignment: TextInput.AlignVCenter
                color: weather.theme.foreground
                selectionColor: weather.theme.accent
                font: weather.font
                text: weather.query
                onTextEdited: weather.query = text
                Keys.onEscapePressed: weather.searching = false
                Keys.onReturnPressed: weather.choose()
                Keys.onEnterPressed: weather.choose()
                Keys.onPressed: event => {
                  const count = weather.options.length
                  if (!count) return
                  if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab) weather.pick = (weather.pick + 1) % count
                  else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) weather.pick = (weather.pick - 1 + count) % count
                  else return
                  event.accepted = true
                }

                Text {
                  textFormat: Text.PlainText
                  anchors.verticalCenter: parent.verticalCenter
                  visible: !input.text
                  color: weather.theme.foreground
                  opacity: 0.5
                  font: weather.font
                  text: "Search a city…"
                }
              }
            }

            Repeater {
              model: weather.searching ? weather.options : []

              Rectangle {
                id: option
                required property var modelData
                required property int index
                readonly property bool current: weather.pick === index

                Layout.fillWidth: true
                implicitHeight: modelData.detail ? 46 : 34
                radius: 6
                color: current ? weather.theme.lighterBackground : "transparent"

                Column {
                  anchors {
                    left: parent.left
                    leftMargin: 12
                    right: parent.right
                    rightMargin: 12
                    verticalCenter: parent.verticalCenter
                  }

                  Label {
                    width: parent.width
                    color: option.modelData.zone ? weather.theme.accent : weather.theme.foreground
                    text: option.modelData.name
                  }

                  Detail {
                    visible: !!option.modelData.detail
                    width: parent.width
                    text: option.modelData.detail
                  }
                }

                MouseArea {
                  cursorShape: Qt.PointingHandCursor
                  anchors.fill: parent
                  hoverEnabled: true
                  onEntered: weather.pick = option.index
                  onClicked: {
                    weather.pick = option.index
                    weather.choose()
                  }
                }
              }
            }

            Detail {
              visible: weather.searching && weather.query.trim().length >= 2 && !searcher.running && weather.results.length === 0
              Layout.fillWidth: true
              Layout.leftMargin: 12
              text: "No place matches"
            }

            Label {
              visible: !!weather.message
              Layout.fillWidth: true
              wrapMode: Text.Wrap
              color: weather.theme.red
              text: weather.message
            }

            RowLayout {
              visible: !weather.searching && !!weather.report
              Layout.fillWidth: true
              Layout.topMargin: 12
              Layout.leftMargin: 12
              Layout.rightMargin: 12
              spacing: 16

              Glyph {
                font.pixelSize: 34
                color: weather.theme.accent
                text: weather.report ? weather.glyph(weather.report.current.code, weather.report.current.day) : ""
              }

              Column {
                Layout.fillWidth: true

                Label {
                  font.pixelSize: 30
                  font.bold: true
                  text: weather.degrees(weather.report?.current?.temperature) + "C"
                }

                Detail {
                  opacity: 0.8
                  font.pixelSize: weather.font.pixelSize
                  text: weather.report?.current?.condition ?? ""
                }
              }

              Column {
                Detail {
                  text: "Feels " + weather.degrees(weather.report?.current?.feels)
                }
                Detail {
                  text: "Wind " + Math.round(weather.report?.current?.wind ?? 0) + " km/h"
                }
                Detail {
                  text: "Humidity " + (weather.report?.current?.humidity ?? "—") + " %"
                }
                Detail {
                  color: (weather.report?.days?.[0]?.rain ?? 0) >= 30 ? weather.theme.accent : weather.theme.foreground
                  text: "Rain today " + (weather.report?.days?.[0]?.rain ?? 0) + " % · " + weather.millimetres(weather.report?.days?.[0]?.mm)
                }
              }
            }

            Row {
              id: hours
              visible: !weather.searching && !!weather.report
              Layout.fillWidth: true
              Layout.topMargin: 14

              Repeater {
                model: weather.report?.hours ?? []

                Column {
                  id: hour
                  required property var modelData
                  width: hours.width / Math.max(1, weather.report?.hours?.length ?? 1)
                  spacing: 4

                  Detail {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: hour.modelData.time.slice(11, 13)
                  }
                  Glyph {
                    width: parent.width
                    font.pixelSize: 12
                    text: weather.glyph(hour.modelData.code, hour.modelData.day)
                  }
                  Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: weather.font.pixelSize - 1
                    text: weather.degrees(hour.modelData.temperature)
                  }
                  Detail {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    color: (hour.modelData.rain ?? 0) >= 30 ? weather.theme.accent : weather.theme.foreground
                    opacity: (hour.modelData.rain ?? 0) >= 30 ? 0.9 : 0.45
                    font.pixelSize: weather.font.pixelSize - 3
                    text: (hour.modelData.rain ?? 0) + "%"
                  }
                  Detail {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    color: weather.theme.accent
                    opacity: (hour.modelData.mm ?? 0) > 0 ? 0.9 : 0
                    font.pixelSize: weather.font.pixelSize - 3
                    text: (hour.modelData.mm ?? 0).toFixed(1)
                  }
                }
              }
            }

            ColumnLayout {
              visible: !weather.searching && !!weather.report
              Layout.fillWidth: true
              Layout.topMargin: 10
              spacing: 2

              Repeater {
                model: weather.report?.days ?? []

                RowLayout {
                  id: day
                  required property var modelData
                  required property int index
                  Layout.fillWidth: true
                  Layout.leftMargin: 12
                  Layout.rightMargin: 12
                  implicitHeight: 26
                  spacing: 10

                  Label {
                    Layout.preferredWidth: 52
                    font.bold: day.index === 0
                    text: weather.dayName(day.modelData.date, day.index)
                  }
                  Glyph {
                    Layout.preferredWidth: 20
                    font.pixelSize: 12
                    text: weather.glyph(day.modelData.code, true)
                  }
                  Detail {
                    Layout.fillWidth: true
                    text: day.modelData.condition
                  }
                  Detail {
                    Layout.preferredWidth: 38
                    horizontalAlignment: Text.AlignRight
                    color: (day.modelData.rain ?? 0) >= 30 ? weather.theme.accent : weather.theme.foreground
                    opacity: (day.modelData.rain ?? 0) >= 30 ? 0.9 : 0.45
                    text: (day.modelData.rain ?? 0) + "%"
                  }
                  Detail {
                    Layout.preferredWidth: 58
                    horizontalAlignment: Text.AlignRight
                    color: (day.modelData.mm ?? 0) > 0 ? weather.theme.accent : weather.theme.foreground
                    opacity: (day.modelData.mm ?? 0) > 0 ? 0.9 : 0.45
                    text: weather.millimetres(day.modelData.mm)
                  }
                  Detail {
                    Layout.preferredWidth: 34
                    horizontalAlignment: Text.AlignRight
                    text: weather.degrees(day.modelData.min)
                  }
                  Label {
                    Layout.preferredWidth: 34
                    horizontalAlignment: Text.AlignRight
                    text: weather.degrees(day.modelData.max)
                  }
                }
              }
            }

            Rectangle {
              visible: !weather.searching
              Layout.fillWidth: true
              Layout.topMargin: 8
              implicitHeight: 34
              radius: 6
              color: weather.selected === "refresh" ? weather.theme.lighterBackground : "transparent"

              Label {
                anchors {
                  left: parent.left
                  leftMargin: 12
                  verticalCenter: parent.verticalCenter
                }
                text: reporter.running ? "Refreshing…" : "Refresh"
              }

              Detail {
                anchors {
                  right: parent.right
                  rightMargin: 12
                  verticalCenter: parent.verticalCenter
                }
                visible: !!weather.report
                text: "Updated " + Qt.formatDateTime(weather.updated, "HH:mm") + " · Open-Meteo"
              }

              MouseArea {
                cursorShape: Qt.PointingHandCursor
                anchors.fill: parent
                hoverEnabled: true
                onEntered: weather.selected = "refresh"
                onClicked: weather.refresh()
              }
            }

            Detail {
              Layout.fillWidth: true
              Layout.topMargin: 8
              wrapMode: Text.Wrap
              text: weather.searching
                ? "↑↓ choose · Enter saves the place on this machine · Esc goes back"
                : "↑↓ select · Enter acts · / searches a city · Esc closes"
            }
          }
        }
      }
    }
  }
}
