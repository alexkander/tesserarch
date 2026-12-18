import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
  id: calendar

  required property var theme
  required property font font
  required property var clocks
  required property var compositor
  property bool open: false
  property date selected: new Date()
  property int year: selected.getFullYear()
  property int month: selected.getMonth()
  property string message: ""
  property string section: "days"
  property int zoneIndex: 0

  readonly property var monthNames: ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
  readonly property var dayNames: ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
  readonly property date today: clock.date
  readonly property var weeks: {
    const first = new Date(year, month, 1)
    const start = new Date(year, month, 1 - (first.getDay() + 6) % 7)
    const rows = []
    for (let week = 0; week < 6; week++) {
      const days = []
      for (let day = 0; day < 7; day++) days.push(new Date(start.getFullYear(), start.getMonth(), start.getDate() + week * 7 + day))
      rows.push({ number: isoWeek(days[0]), days: days })
    }
    return rows
  }

  function toggle() {
    open = !open
    if (open) {
      section = "days"
      zoneIndex = Math.max(0, clocks.zones.findIndex(z => z.pinned))
      goToday()
    }
  }

  function switchSection() {
    section = section === "days" && clocks.zones.length ? "zones" : "days"
  }

  function moveZone(step) {
    const count = clocks.zones.length
    if (count) zoneIndex = (zoneIndex + step + count) % count
  }

  function togglePin(index) {
    const zone = clocks.zones[index]
    if (!zone) return
    Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/tess", "clock", ...(zone.pinned ? ["unpin"] : ["pin", zone.zone])])
  }

  function sameDay(a, b) {
    return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate()
  }

  function select(date) {
    selected = date
    year = date.getFullYear()
    month = date.getMonth()
    message = ""
  }

  function goToday() {
    select(new Date(today.getFullYear(), today.getMonth(), today.getDate()))
  }

  function moveDays(count) {
    select(new Date(selected.getFullYear(), selected.getMonth(), selected.getDate() + count))
  }

  function moveMonths(count) {
    const target = new Date(selected.getFullYear(), selected.getMonth() + count, 1)
    const last = new Date(target.getFullYear(), target.getMonth() + 1, 0).getDate()
    select(new Date(target.getFullYear(), target.getMonth(), Math.min(selected.getDate(), last)))
  }

  function isoWeek(date) {
    const thursday = new Date(date.getFullYear(), date.getMonth(), date.getDate() + 3 - (date.getDay() + 6) % 7)
    const firstThursday = new Date(thursday.getFullYear(), 0, 4)
    return 1 + Math.round(((thursday - firstThursday) / 86400000 - 3 + (firstThursday.getDay() + 6) % 7) / 7)
  }

  function iso(date) {
    return Qt.formatDate(date, "yyyy-MM-dd")
  }

  function longDate(date) {
    return `${dayNames[(date.getDay() + 6) % 7]} ${date.getDate()} ${monthNames[date.getMonth()]} ${date.getFullYear()}`
  }

  function distance(date) {
    const midnight = new Date(today.getFullYear(), today.getMonth(), today.getDate())
    const days = Math.round((new Date(date.getFullYear(), date.getMonth(), date.getDate()) - midnight) / 86400000)
    if (days === 0) return "today"
    if (days === 1) return "tomorrow"
    if (days === -1) return "yesterday"
    return days > 0 ? `in ${days} days` : `${-days} days ago`
  }

  function copy() {
    Quickshell.execDetached(["wl-copy", "--", iso(selected)])
    message = "Copied " + iso(selected)
  }

  SystemClock {
    id: clock
    precision: SystemClock.Minutes
  }

  IpcHandler {
    target: "calendar"

    function toggle(): void {
      calendar.toggle()
    }
  }

  component Label: Text {
    color: calendar.theme.foreground
    font.family: calendar.font.family
    font.pixelSize: calendar.font.pixelSize
  }

  component Detail: Label {
    opacity: 0.6
    font.pixelSize: calendar.font.pixelSize - 2
  }

  component Arrow: Rectangle {
    id: arrow
    property string glyph
    signal activated
    implicitWidth: 28
    implicitHeight: 28
    radius: 6
    color: hover.containsMouse ? calendar.theme.lighterBackground : "transparent"

    Text {
      anchors.centerIn: parent
      color: calendar.theme.foreground
      font.family: "Font Awesome 7 Free"
      font.weight: Font.Black
      font.pixelSize: 11
      text: arrow.glyph
    }

    MouseArea {
      id: hover
      cursorShape: Qt.PointingHandCursor
      anchors.fill: parent
      hoverEnabled: true
      onClicked: arrow.activated()
    }
  }

  LazyLoader {
    active: calendar.open

    PanelWindow {
      screen: Quickshell.screens.find(s => s.name === calendar.compositor.focusedScreen) ?? null
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "calendar"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      MouseArea {
        anchors.fill: parent
        onClicked: calendar.open = false
      }

      Rectangle {
        anchors {
          right: parent.right
          bottom: parent.bottom
          rightMargin: 8
          bottomMargin: 34
        }
        width: 380
        height: content.implicitHeight + 40
        color: calendar.theme.background
        border.color: calendar.theme.accent
        border.width: 2
        radius: 10
        focus: true

        MouseArea {
          anchors.fill: parent
        }

        Keys.onEscapePressed: calendar.toggle()
        Keys.onPressed: event => {
          const shift = event.modifiers & Qt.ShiftModifier
          if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) calendar.switchSection()
          else if (calendar.section === "zones") {
            if (event.key === Qt.Key_Up || event.key === Qt.Key_K) calendar.moveZone(-1)
            else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) calendar.moveZone(1)
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space || event.key === Qt.Key_P) calendar.togglePin(calendar.zoneIndex)
            else return
          }
          else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) calendar.moveDays(-1)
          else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) calendar.moveDays(1)
          else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) calendar.moveDays(-7)
          else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) calendar.moveDays(7)
          else if (event.key === Qt.Key_PageUp || event.key === Qt.Key_BracketLeft) calendar.moveMonths(shift ? -12 : -1)
          else if (event.key === Qt.Key_PageDown || event.key === Qt.Key_BracketRight) calendar.moveMonths(shift ? 12 : 1)
          else if (event.key === Qt.Key_BraceLeft) calendar.moveMonths(-12)
          else if (event.key === Qt.Key_BraceRight) calendar.moveMonths(12)
          else if (event.key === Qt.Key_T || event.key === Qt.Key_Home) calendar.goToday()
          else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) calendar.copy()
          else return
          event.accepted = true
        }

        ColumnLayout {
          id: content
          anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: 20
          }
          spacing: 6

          Label {
            Layout.fillWidth: true
            font.bold: true
            text: "Calendar"
          }

          RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 6
            spacing: 12

            Label {
              font.pixelSize: 30
              font.bold: true
              text: Qt.formatTime(calendar.today, "HH:mm")
            }

            Column {
              Layout.fillWidth: true

              Label {
                text: calendar.longDate(calendar.today)
              }

              Detail {
                text: "Week " + calendar.isoWeek(calendar.today)
              }
            }
          }

          Repeater {
            model: calendar.clocks.zones

            Rectangle {
              id: zone
              required property var modelData
              required property int index
              readonly property date wall: calendar.clocks.wallTime(modelData, calendar.today)
              readonly property bool otherDay: !calendar.sameDay(wall, calendar.today)
              readonly property bool current: calendar.section === "zones" && calendar.zoneIndex === index

              Layout.fillWidth: true
              Layout.topMargin: index === 0 ? 6 : -4
              implicitHeight: 24
              radius: 6
              color: current ? calendar.theme.lighterBackground : "transparent"

              RowLayout {
                anchors {
                  fill: parent
                  leftMargin: 6
                  rightMargin: 8
                }
                spacing: 10

                Text {
                  Layout.preferredWidth: 14
                  color: calendar.theme.accent
                  font.family: "Font Awesome 7 Free"
                  font.weight: Font.Black
                  font.pixelSize: 10
                  opacity: zone.modelData.pinned ? 1 : 0
                  text: "\uf08d"
                }

                Label {
                  Layout.fillWidth: true
                  elide: Text.ElideRight
                  color: zone.modelData.pinned ? calendar.theme.accent : calendar.theme.foreground
                  text: zone.modelData.label === zone.modelData.city ? zone.modelData.label : zone.modelData.label + "  " + zone.modelData.city
                }

                Detail {
                  text: (zone.otherDay ? calendar.dayNames[(zone.wall.getDay() + 6) % 7].slice(0, 3) + " " + zone.wall.getDate() + " · " : "") + calendar.clocks.difference(zone.modelData, calendar.today)
                }

                Label {
                  Layout.preferredWidth: 48
                  horizontalAlignment: Text.AlignRight
                  font.bold: true
                  text: Qt.formatTime(zone.wall, "HH:mm")
                }
              }

              MouseArea {
                cursorShape: Qt.PointingHandCursor
                anchors.fill: parent
                hoverEnabled: true
                onEntered: {
                  calendar.section = "zones"
                  calendar.zoneIndex = zone.index
                }
                onClicked: calendar.togglePin(zone.index)
              }
            }
          }

          RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 10
            spacing: 4

            Label {
              Layout.fillWidth: true
              font.bold: true
              text: calendar.monthNames[calendar.month] + " " + calendar.year
            }

            Arrow {
              glyph: "\uf053"
              onActivated: calendar.moveMonths(-1)
            }

            Rectangle {
              implicitWidth: todayLabel.implicitWidth + 16
              implicitHeight: 28
              radius: 6
              color: todayHover.containsMouse ? calendar.theme.lighterBackground : "transparent"

              Detail {
                id: todayLabel
                anchors.centerIn: parent
                opacity: 0.8
                text: "Today"
              }

              MouseArea {
                id: todayHover
                cursorShape: Qt.PointingHandCursor
                anchors.fill: parent
                hoverEnabled: true
                onClicked: calendar.goToday()
              }
            }

            Arrow {
              glyph: "\uf054"
              onActivated: calendar.moveMonths(1)
            }
          }

          GridLayout {
            Layout.fillWidth: true
            columns: 8
            columnSpacing: 0
            rowSpacing: 2

            Detail {
              Layout.preferredWidth: 30
              horizontalAlignment: Text.AlignHCenter
              opacity: 0.4
              text: "Wk"
            }

            Repeater {
              model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]

              Detail {
                required property string modelData
                required property int index
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                opacity: index >= 5 ? 0.45 : 0.7
                text: modelData
              }
            }

            Repeater {
              model: calendar.weeks.length * 8

              Item {
                id: cell
                required property int index
                readonly property int row: Math.floor(index / 8)
                readonly property int column: index % 8
                readonly property var week: calendar.weeks[row]
                readonly property date day: column > 0 ? week.days[column - 1] : new Date()
                readonly property bool inMonth: column > 0 && day.getMonth() === calendar.month
                readonly property bool isToday: column > 0 && calendar.sameDay(day, calendar.today)
                readonly property bool isSelected: column > 0 && calendar.sameDay(day, calendar.selected)

                Layout.fillWidth: column > 0
                Layout.preferredWidth: column > 0 ? 40 : 30
                implicitHeight: 34

                Detail {
                  visible: cell.column === 0
                  anchors.centerIn: parent
                  opacity: 0.4
                  text: cell.week.number
                }

                Rectangle {
                  visible: cell.column > 0
                  anchors.centerIn: parent
                  width: 34
                  height: 30
                  radius: 6
                  color: cell.isToday ? calendar.theme.accent : cell.isSelected ? calendar.theme.lighterBackground : "transparent"
                  border.color: cell.isSelected ? calendar.theme.foreground : "transparent"
                  border.width: cell.isSelected ? 1 : 0

                  Label {
                    anchors.centerIn: parent
                    color: cell.isToday ? calendar.theme.background : calendar.theme.foreground
                    opacity: cell.isToday ? 1 : cell.inMonth ? (cell.column >= 6 ? 0.6 : 1) : 0.25
                    font.bold: cell.isToday
                    text: cell.column > 0 ? cell.day.getDate() : ""
                  }

                  MouseArea {
                    cursorShape: Qt.PointingHandCursor
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: {
                      calendar.section = "days"
                      calendar.selected = cell.day
                    }
                    onClicked: calendar.select(cell.day)
                    onDoubleClicked: calendar.copy()
                    onWheel: wheel => calendar.moveMonths(wheel.angleDelta.y > 0 ? -1 : 1)
                  }
                }
              }
            }
          }

          Label {
            Layout.fillWidth: true
            Layout.topMargin: 6
            elide: Text.ElideRight
            text: calendar.longDate(calendar.selected)
          }

          Detail {
            Layout.fillWidth: true
            color: calendar.message ? calendar.theme.accent : calendar.theme.foreground
            opacity: calendar.message ? 1 : 0.6
            text: calendar.message || ("Week " + calendar.isoWeek(calendar.selected) + " · " + calendar.distance(calendar.selected))
          }

          Detail {
            Layout.fillWidth: true
            Layout.topMargin: 8
            wrapMode: Text.Wrap
            text: calendar.section === "zones"
              ? "↑↓ zones · Enter pins the zone in the bar, or unpins it · Tab back to the days · Esc closes"
              : "←→↑↓ days · PgUp/PgDn months, with Shift years · t today · Enter copies the date" + (calendar.clocks.zones.length ? " · Tab zones" : "") + " · Esc closes"
          }
        }
      }
    }
  }
}
