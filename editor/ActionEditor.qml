import QtQuick
import QtQuick.Layouts
import qs.Commons
import "Catalog.js" as Catalog

// What a tap or a hold does.
ColumnLayout {
  id: root
  property var editor: null
  property var action: null
  property bool optional: false
  readonly property string type: action ? action.type : ""
  signal edited(var action)
  spacing: Style.space(8)
  function set(key, value) { var a = editor.copy(action); a[key] = value; edited(a) }

  Select {
    Layout.fillWidth: true
    objectName: root.optional ? "holdType" : "tapType"
    options: (root.optional ? [{ value: "", label: "Nothing" }] : []).concat(Catalog.actions)
    modelValue: root.type
    onChanged: value => { if (root.editor.commitFields()) root.edited(value ? root.editor.defaultAction(value) : null) }
  }
  Loader {
    Layout.fillWidth: true
    visible: active
    active: root.type !== ""
    sourceComponent: ({ key: keyEditor, media: mediaEditor, workspace: workspaceEditor, launch: launchEditor, command: commandEditor, preset: presetEditor, page: pageEditor })[root.type] || null
  }
  Component { id: keyEditor; KeyRecorder { editor: root.editor; action: root.action; onRecorded: (key, modifiers) => root.edited({ type: "key", key: key, modifiers: modifiers }) } }
  Component { id: mediaEditor; Select { options: Catalog.mediaCommands; modelValue: root.action ? root.action.command || "" : ""; onChanged: value => root.set("command", value) } }
  Component {
    id: workspaceEditor
    RowLayout {
      spacing: Style.space(8)
      DraftField {
        objectName: "workspaceNumber"; editor: root.editor
        Layout.preferredWidth: Style.space(64)
        text: root.action ? String(root.action.workspace || 1) : "1"
        validator: IntValidator { bottom: 1; top: 99 }
        applyValue: value => root.set("workspace", Number.fromLocaleString(Qt.locale(validator.locale), value))
      }
      Hint { text: "Workspace number, 1 to 99"; Layout.fillWidth: true }
    }
  }
  Component {
    id: launchEditor
    AppPicker {
      placeholder: "Search apps"
      options: root.editor.launchOptions(root.action ? root.action.desktop : "")
      modelValue: root.action ? root.action.desktop || "" : ""
      onChanged: value => root.set("desktop", value)
    }
  }
  Component {
    id: commandEditor
    ColumnLayout {
      spacing: Style.space(6)
      DraftField {
        objectName: "commandLine"; editor: root.editor
        Layout.fillWidth: true
        text: root.action ? Catalog.joinCommand(root.action.argv) : ""
        placeholderText: "program argument"
        applyValue: value => root.set("argv", Catalog.splitCommand(value))
      }
      RowLayout {
        spacing: Style.space(8)
        Hint { Layout.fillWidth: true; text: root.action && root.action.detached ? "Starts a program that stays open." : "Runs once and stops after 30 seconds." }
        Btn { text: "Stays open"; bordered: true; selected: Boolean(root.action && root.action.detached); onClicked: root.set("detached", !root.action.detached) }
      }
    }
  }
  Component { id: presetEditor; Select { options: root.editor.presetOptions; modelValue: root.action ? root.action.preset || "" : ""; onChanged: value => root.set("preset", value) } }
  Component { id: pageEditor; Select { options: root.editor.pageOptions; modelValue: root.action ? root.action.page || "" : ""; onChanged: value => root.set("page", value) } }
}
