import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import "Catalog.js" as Catalog

// Click, then press the keys. Hyprland keeps Super shortcuts for itself, so
// modifiers can also be switched on by hand.
RowLayout {
  id: root
  property var action: ({})
  property var editor: null
  property bool recording: false
  signal recorded(string key, var modifiers)
  spacing: Style.space(6)
  onRecordingChanged: if (editor) editor.recordingKeys = recording
  Component.onDestruction: if (recording && editor) editor.recordingKeys = false

  Btn {
    id: capture
    objectName: "recordKeys"
    Layout.fillWidth: true
    implicitHeight: Style.spacing.controlHeight
    bordered: true
    selected: root.recording
    text: root.recording ? "Press the keys now" : Catalog.chordLabel(root.action) || "Record keys"
    tooltipText: root.recording ? "" : "Click, then press the keys you want"
    onClicked: root.recording = !root.recording
    onActiveFocusChanged: if (!activeFocus) root.recording = false
    Keys.priority: Keys.BeforeItem
    Keys.onShortcutOverride: event => event.accepted = root.recording
    Keys.onPressed: event => {
      if (!root.recording) return
      event.accepted = true
      var key = Catalog.keyName(event.key)
      if (!key) return
      var held = [[Qt.ControlModifier, "ctrl"], [Qt.AltModifier, "alt"], [Qt.ShiftModifier, "shift"], [Qt.MetaModifier, "logo"]]
      root.recording = false
      root.recorded(key, held.filter(m => event.modifiers & m[0]).map(m => m[1]))
    }
  }
  Repeater {
    model: ["ctrl", "alt", "shift", "logo"]
    Btn {
      required property string modelData
      implicitHeight: Style.spacing.controlHeight
      horizontalPadding: Style.space(7)
      text: Catalog.modifierNames[modelData]
      selected: Boolean(root.action && (root.action.modifiers || []).includes(modelData))
      onClicked: {
        var mods = (root.action.modifiers || []).slice(), at = mods.indexOf(modelData)
        if (at < 0) mods.push(modelData); else mods.splice(at, 1)
        root.recorded(root.action.key, mods)
      }
    }
  }
}
