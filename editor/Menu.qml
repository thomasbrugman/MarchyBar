import QtQuick
import QtQuick.Controls as Controls
import qs.Commons
import qs.Commons as Commons

// A small menu under a button. `items`: [{ label, icon, action, danger }].
Controls.Popup {
  id: root
  property var items: []
  padding: Style.space(4)
  focus: true
  closePolicy: Controls.Popup.CloseOnPressOutsideParent | Controls.Popup.CloseOnEscape
  background: Rectangle {
    color: Commons.Color.popups.background
    border.color: Util.alpha(Commons.Color.foreground, 0.22); border.width: 1
    radius: Style.cornerRadius
  }
  onOpened: if (rows.count) rows.itemAt(0).forceActiveFocus()
  contentItem: Column {
    Repeater {
      id: rows
      model: root.items
      Btn {
        required property var modelData
        required property int index
        width: Style.space(200)
        leftAlign: true
        iconText: modelData.icon || ""
        text: modelData.label
        foreground: modelData.danger ? Commons.Color.urgent : Commons.Color.popups.text
        Keys.onDownPressed: rows.itemAt(Math.min(rows.count - 1, index + 1)).forceActiveFocus()
        Keys.onUpPressed: rows.itemAt(Math.max(0, index - 1)).forceActiveFocus()
        onClicked: { root.close(); modelData.action() }
      }
    }
  }
}
