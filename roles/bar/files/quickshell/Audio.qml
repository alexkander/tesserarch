import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Wayland

Scope {
  id: audio

  required property var theme
  required property font font
  required property var compositor
  property bool open: false

  readonly property string iconFont: "Font Awesome 7 Free"
  readonly property real step: 0.05

  readonly property var nodes: Pipewire.nodes.values
  readonly property var sink: Pipewire.defaultAudioSink
  readonly property var source: Pipewire.defaultAudioSource
  property var unplugged: []
  readonly property var sinks: nodes.filter(n => n.type === PwNodeType.AudioSink
    && (n === sink || !unplugged.includes(n.name))).sort(byLabel)
  readonly property var sources: nodes.filter(n => n.type === PwNodeType.AudioSource).sort(byLabel)
  readonly property var apps: nodes.filter(n => n.type === PwNodeType.AudioOutStream).sort(byLabel)

  readonly property real volume: sink?.audio?.volume ?? 0
  readonly property bool muted: sink?.audio?.muted ?? true

  readonly property var items: [
    ...(sink ? ["out"] : []), ...(sinks.length > 1 ? sinks.map(n => "sink:" + n.id) : []),
    ...(source ? ["in"] : []), ...(sources.length > 1 ? sources.map(n => "source:" + n.id) : []),
    ...apps.map(n => "app:" + n.id)
  ]
  property string selected: "out"
  property var shown: null

  function label(node) {
    if (!node) return ""
    if (node.isStream) {
      const app = node.properties["application.name"] || node.name
      const media = node.properties["media.name"] ?? ""
      return media && media !== app ? `${app} · ${media}` : app
    }
    return node.description || node.nickname || node.name
  }

  function byLabel(a, b) {
    return label(a).localeCompare(label(b))
  }

  function toggle() {
    open = !open
    if (open) {
      selected = items[0] ?? "out"
      plugged.running = true
    }
  }

  function move(delta) {
    if (!items.length) return
    const index = items.indexOf(selected)
    selected = items[index < 0 ? 0 : (index + delta + items.length) % items.length]
  }

  function node(key) {
    if (key === "out") return sink
    if (key === "in") return source
    const id = Number(key.split(":")[1])
    return nodes.find(n => n.id === id) ?? null
  }

  function hasVolume(key) {
    return key === "out" || key === "in" || key.startsWith("app:")
  }

  function setVolume(target, value) {
    if (!target?.audio) return
    target.audio.volume = Math.max(0, Math.min(1, Math.round(value * 100) / 100))
    if (target.audio.muted && value > 0) target.audio.muted = false
  }

  function nudge(key, delta) {
    if (!hasVolume(key)) return
    const target = node(key)
    if (target?.audio) setVolume(target, target.audio.volume + delta)
  }

  function choose() {
    const target = node(selected)
    if (!target) return
    if (hasVolume(selected)) {
      if (target.audio) target.audio.muted = !target.audio.muted
    } else if (selected.startsWith("sink:")) Pipewire.preferredDefaultAudioSink = target
    else Pipewire.preferredDefaultAudioSource = target
  }

  function percent(target) {
    return Math.round((target?.audio?.volume ?? 0) * 100)
  }

  function speaker(target) {
    if (!target?.audio || target.audio.muted || target.audio.volume === 0) return "\uf6a9"
    return target.audio.volume < 0.5 ? "\uf027" : "\uf028"
  }

  function deviceGlyph(target) {
    const name = target?.name ?? ""
    if (!target?.isSink) return "\uf130"
    if (name.startsWith("bluez")) return "\uf025"
    if (/hdmi/i.test(name + label(target))) return "\uf26c"
    return "\uf028"
  }

  onItemsChanged: if (!items.includes(selected)) selected = items[0] ?? "out"
  onSinkChanged: plugged.running = true

  Process {
    id: plugged
    running: true
    command: ["pactl", "-f", "json", "list", "sinks"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          audio.unplugged = JSON.parse(text)
            .filter(s => s.ports?.find(p => p.name === s.active_port)?.availability === "not available")
            .map(s => s.name)
        } catch (error) {
          audio.unplugged = []
        }
      }
    }
  }

  PwObjectTracker {
    objects: [audio.sink, audio.source, ...audio.sinks, ...audio.sources, ...audio.apps].filter(n => n)
  }

  IpcHandler {
    target: "audio"

    function toggle(): void {
      audio.toggle()
    }
  }

  component Glyph: Text {
    color: audio.theme.foreground
    font.family: audio.iconFont
    font.weight: Font.Black
    font.pixelSize: 15
  }

  component Label: Text {
    color: audio.theme.foreground
    font.family: audio.font.family
    font.pixelSize: audio.font.pixelSize
    elide: Text.ElideRight
  }

  component Caption: Label {
    opacity: 0.6
    font.pixelSize: audio.font.pixelSize - 2
    font.capitalization: Font.AllUppercase
    font.letterSpacing: 1
  }

  component VolumeRow: Rectangle {
    id: row
    required property string key
    required property string title
    property string glyph: audio.speaker(target)
    readonly property var target: audio.node(key)
    readonly property bool current: audio.selected === key
    readonly property bool silent: target?.audio?.muted ?? true

    onCurrentChanged: if (current) audio.shown = row
    Layout.fillWidth: true
    implicitHeight: 56
    radius: 6
    color: current ? audio.theme.lighterBackground : "transparent"

    MouseArea {
      anchors.fill: parent
      hoverEnabled: true
      onEntered: audio.selected = row.key
      onWheel: wheel => audio.nudge(row.key, wheel.angleDelta.y > 0 ? audio.step : -audio.step)
    }

    Glyph {
      id: mute
      anchors {
        left: parent.left
        leftMargin: 12
        verticalCenter: parent.verticalCenter
      }
      width: 20
      horizontalAlignment: Text.AlignHCenter
      color: row.silent ? audio.theme.red : audio.theme.accent
      text: row.glyph

      MouseArea {
        cursorShape: Qt.PointingHandCursor
        anchors.fill: parent
        anchors.margins: -6
        onClicked: {
          audio.selected = row.key
          audio.choose()
        }
      }
    }

    Label {
      id: name
      anchors {
        left: mute.right
        leftMargin: 12
        right: amount.left
        rightMargin: 8
        top: parent.top
        topMargin: 8
      }
      text: row.title
    }

    Label {
      id: amount
      anchors {
        right: parent.right
        rightMargin: 12
        verticalCenter: name.verticalCenter
      }
      opacity: row.silent ? 0.5 : 1
      text: row.silent ? "muted" : audio.percent(row.target) + "%"
    }

    Rectangle {
      id: track
      anchors {
        left: name.left
        right: amount.right
        bottom: parent.bottom
        bottomMargin: 12
      }
      height: 6
      radius: 3
      color: audio.theme.background

      Rectangle {
        width: parent.width * (row.target?.audio?.volume ?? 0)
        height: parent.height
        radius: 3
        color: row.silent ? audio.theme.foreground : audio.theme.accent
        opacity: row.silent ? 0.3 : 1
      }

      MouseArea {
        cursorShape: Qt.PointingHandCursor
        anchors.fill: parent
        anchors.margins: -6
        function set(mouse) {
          audio.selected = row.key
          audio.setVolume(row.target, mouse.x / track.width)
        }
        onPressed: mouse => set(mouse)
        onPositionChanged: mouse => { if (pressed) set(mouse) }
      }
    }
  }

  component DeviceRow: Rectangle {
    id: row
    required property var modelData
    required property string kind
    readonly property var device: modelData
    readonly property string key: kind + ":" + device.id
    readonly property bool current: audio.selected === key
    readonly property bool chosen: device === (kind === "sink" ? audio.sink : audio.source)

    onCurrentChanged: if (current) audio.shown = row
    Layout.fillWidth: true
    implicitHeight: 40
    radius: 6
    color: current ? audio.theme.lighterBackground : "transparent"
    border.color: chosen ? Qt.alpha(audio.theme.accent, 0.5) : "transparent"
    border.width: 1

    Glyph {
      id: kindGlyph
      anchors {
        left: parent.left
        leftMargin: 12
        verticalCenter: parent.verticalCenter
      }
      width: 20
      horizontalAlignment: Text.AlignHCenter
      font.pixelSize: 13
      color: row.chosen ? audio.theme.accent : audio.theme.foreground
      opacity: row.chosen ? 1 : 0.6
      text: audio.deviceGlyph(row.device)
    }

    Label {
      anchors {
        left: kindGlyph.right
        leftMargin: 12
        right: parent.right
        rightMargin: 12
        verticalCenter: parent.verticalCenter
      }
      color: row.chosen ? audio.theme.accent : audio.theme.foreground
      text: audio.label(row.device) + (row.chosen ? "" : row.current ? "  · Enter to use" : "")
    }

    MouseArea {
      cursorShape: Qt.PointingHandCursor
      anchors.fill: parent
      hoverEnabled: true
      onEntered: audio.selected = row.key
      onClicked: {
        audio.selected = row.key
        audio.choose()
      }
    }
  }

  LazyLoader {
    active: audio.open

    PanelWindow {
      screen: Quickshell.screens.find(s => s.name === audio.compositor.focusedScreen) ?? null
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "audio"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      MouseArea {
        anchors.fill: parent
        onClicked: audio.open = false
      }

      Rectangle {
        anchors {
          right: parent.right
          bottom: parent.bottom
          rightMargin: 8
          bottomMargin: 34
        }
        width: 440
        height: Math.min(content.implicitHeight + 40, parent.height * 0.85)
        color: audio.theme.background
        border.color: audio.theme.accent
        border.width: 2
        radius: 10
        focus: true

        MouseArea {
          anchors.fill: parent
        }

        Keys.onEscapePressed: audio.toggle()
        Keys.onPressed: event => {
          const fine = event.modifiers & Qt.ShiftModifier ? 0.01 : audio.step
          if (event.key === Qt.Key_Down || event.key === Qt.Key_J || event.key === Qt.Key_Tab) audio.move(1)
          else if (event.key === Qt.Key_Up || event.key === Qt.Key_K || event.key === Qt.Key_Backtab) audio.move(-1)
          else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) audio.nudge(audio.selected, fine)
          else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) audio.nudge(audio.selected, -fine)
          else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space || event.key === Qt.Key_M) audio.choose()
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

          Connections {
            target: audio
            function onShownChanged() {
              const row = audio.shown
              if (!row) return
              const top = row.mapToItem(content, 0, 0).y
              if (top < view.contentY) view.contentY = top
              else if (top + row.height > view.contentY + view.height) view.contentY = top + row.height - view.height
            }
          }

          ColumnLayout {
            id: content
            width: view.width
            spacing: 6

            Label {
              Layout.fillWidth: true
              Layout.bottomMargin: 6
              font.bold: true
              text: "Audio"
            }

            Label {
              visible: !audio.sink && !audio.source
              Layout.fillWidth: true
              wrapMode: Text.Wrap
              opacity: 0.6
              text: Pipewire.ready ? "No audio devices" : "PipeWire is not running"
            }

            Caption {
              visible: !!audio.sink
              text: "Output"
            }

            VolumeRow {
              visible: !!audio.sink
              key: "out"
              title: audio.label(audio.sink)
            }

            Repeater {
              model: audio.sinks.length > 1 ? audio.sinks : []
              DeviceRow {
                kind: "sink"
              }
            }

            Caption {
              visible: !!audio.source
              Layout.topMargin: 6
              text: "Input"
            }

            VolumeRow {
              visible: !!audio.source
              key: "in"
              title: audio.label(audio.source)
              glyph: (audio.source?.audio?.muted ?? true) ? "\uf131" : "\uf130"
            }

            Repeater {
              model: audio.sources.length > 1 ? audio.sources : []
              DeviceRow {
                kind: "source"
              }
            }

            Caption {
              visible: audio.apps.length > 0
              Layout.topMargin: 6
              text: "Apps"
            }

            Repeater {
              model: audio.apps
              VolumeRow {
                required property var modelData
                key: "app:" + modelData.id
                title: audio.label(modelData)
              }
            }

            Label {
              Layout.fillWidth: true
              Layout.topMargin: 6
              wrapMode: Text.Wrap
              opacity: 0.5
              font.pixelSize: audio.font.pixelSize - 2
              text: "←/→ volume (Shift: 1%) · Enter mutes, or uses the device · Esc closes"
            }
          }
        }
      }
    }
  }
}
