import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
  id: wallpaper

  required property var theme
  property string path: ""
  property bool stateRead: false
  property int fadeDuration: 800

  readonly property string folder: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/wallpapers"
  readonly property string stateDir: Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"

  function choose(next) {
    const files = []
    for (let i = 0; i < images.count; i++) files.push(images.get(i, "filePath"))
    if (!files.length) return
    const current = files.indexOf(path)
    const pick = next ? files[(current + 1) % files.length]
      : current >= 0 ? path : files[Math.floor(Math.random() * files.length)]
    if (pick === path) return
    path = pick
    Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && printf "%s\\n" "$2" > "$1/wallpaper"', "sh", stateDir, pick])
  }

  function start() {
    if (stateRead && images.status === FolderListModel.Ready) choose(false)
  }

  FolderListModel {
    id: images
    folder: "file://" + wallpaper.folder
    nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp"]
    showDirs: false
    sortField: FolderListModel.Name
    onStatusChanged: wallpaper.start()
    onCountChanged: wallpaper.start()
  }

  FileView {
    path: wallpaper.stateDir + "/wallpaper"
    printErrors: false
    onLoaded: {
      wallpaper.path = text().trim()
      wallpaper.stateRead = true
      wallpaper.start()
    }
    onLoadFailed: {
      wallpaper.stateRead = true
      wallpaper.start()
    }
  }

  IpcHandler {
    target: "wallpaper"

    function next(): void {
      wallpaper.choose(true)
    }
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: window

      required property var modelData
      property Image shown: first
      property Image incoming: second
      property string target: ""

      function show(path) {
        if (!path) return
        if (fade.running) {
          fade.stop()
          settle()
        }
        target = "file://" + path
        if (shown.source.toString() === target) return
        incoming.opacity = 0
        incoming.source = target
        if (incoming.status === Image.Ready) fade.start()
      }

      function settle() {
        const previous = shown
        shown = incoming
        incoming = previous
        shown.z = 0
        shown.opacity = 1
        incoming.z = 1
        incoming.opacity = 0
        incoming.source = ""
      }

      Component.onCompleted: show(wallpaper.path)

      Connections {
        target: wallpaper
        function onPathChanged() {
          window.show(wallpaper.path)
        }
      }

      screen: modelData
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }
      exclusionMode: ExclusionMode.Ignore
      color: wallpaper.theme.background
      WlrLayershell.layer: WlrLayer.Background
      WlrLayershell.namespace: "wallpaper"

      Image {
        id: first
        anchors.fill: parent
        z: 0
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(window.width, window.height)
        asynchronous: true
        cache: false
        onStatusChanged: if (this === window.incoming && status === Image.Ready && source.toString() === window.target) fade.start()
      }

      Image {
        id: second
        anchors.fill: parent
        z: 1
        opacity: 0
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(window.width, window.height)
        asynchronous: true
        cache: false
        onStatusChanged: if (this === window.incoming && status === Image.Ready && source.toString() === window.target) fade.start()
      }

      NumberAnimation {
        id: fade
        target: window.incoming
        property: "opacity"
        from: 0
        to: 1
        duration: wallpaper.fadeDuration
        easing.type: Easing.InOutQuad
        onFinished: window.settle()
      }
    }
  }
}
