import QtQuick
import qs.Ui as Ui

// A dropdown that always shows modelValue, also after undo or a rejected choice.
// Ui.Dropdown assigns value before it emits changed, which drops a plain binding.
Ui.Dropdown {
  id: root
  property string modelValue: ""
  function syncValue() { value = Qt.binding(() => root.modelValue) }
  onChanged: Qt.callLater(syncValue)
  Binding { target: root; property: "value"; value: root.modelValue; restoreMode: Binding.RestoreNone }
}
