import QtQuick
import ".."

// Text that has to be valid before it becomes part of the draft.
KeyboardField {
  id: root
  property var editor: null
  property var applyValue
  property bool pendingEdit: false
  function clearEdit() { pendingEdit = false; if (editor) editor.pendingFields = editor.pendingFields.filter(f => f !== root) }
  function commitEdit() {
    if (!pendingEdit) return true
    if (!acceptableInput) { editor.notify("Complete the highlighted field first", true); forceActiveFocus(); return false }
    try { applyValue(text) } catch (e) { editor.notify(String(e.message || e), true); forceActiveFocus(); return false }
    clearEdit(); return true
  }
  onKeyboardEdited: if (!pendingEdit) { pendingEdit = true; editor.pendingFields = editor.pendingFields.concat([root]) }
  onEditingFinished: commitEdit()
  Component.onDestruction: clearEdit()
}
