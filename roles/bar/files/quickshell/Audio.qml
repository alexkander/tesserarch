import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Scope {
  id: audio

  readonly property real step: 0.05
  readonly property var sink: Pipewire.defaultAudioSink
  readonly property var source: Pipewire.defaultAudioSource
  readonly property real volume: sink?.audio?.volume ?? 0
  readonly property bool muted: sink?.audio?.muted ?? true

  function setVolume(target, value) {
    if (!target?.audio) return
    target.audio.volume = Math.max(0, Math.min(1, Math.round(value * 100) / 100))
    if (target.audio.muted && value > 0) target.audio.muted = false
  }

  function nudge(delta) {
    if (sink?.audio) setVolume(sink, sink.audio.volume + delta)
  }

  function speaker(target) {
    if (!target?.audio || target.audio.muted || target.audio.volume === 0) return ""
    return target.audio.volume < 0.5 ? "" : ""
  }

  PwObjectTracker {
    objects: [audio.sink, audio.source].filter(n => n)
  }
}
