import QtQuick
import QtQuick.Controls as Controls
import qs.Commons
import qs.Commons as Commons
import "Catalog.js" as Catalog

Item {
  id: root
  property string icon: ""
  signal picked(string icon)
  implicitWidth: trigger.implicitWidth; implicitHeight: trigger.implicitHeight
  Btn {
    id: trigger
    objectName: "iconPicker"
    bordered: true
    implicitHeight: Style.spacing.controlHeight
    iconText: root.icon; text: root.icon ? "Change" : "Add icon"
    onClicked: popup.opened ? popup.close() : popup.open()
  }
  Controls.Popup {
    id: popup
    y: trigger.height + Style.space(2)
    padding: Style.space(8)
    focus: true
    closePolicy: Controls.Popup.CloseOnPressOutsideParent | Controls.Popup.CloseOnEscape
    background: Rectangle { color: Commons.Color.popups.background; border.color: Util.alpha(Commons.Color.foreground, 0.22); border.width: 1; radius: Style.cornerRadius }
    onOpened: grid.focusAt(Math.max(0, Catalog.buttonIcons.indexOf(root.icon)))
    contentItem: Column {
      spacing: Style.space(6)
      Grid {
        id: grid
        columns: 12
        function focusAt(index) { var item = icons.itemAt(index); if (item) item.forceActiveFocus(Qt.TabFocusReason) }
        Repeater {
          id: icons
          model: Catalog.buttonIcons
          Btn {
            required property string modelData
            required property int index
            Keys.onLeftPressed: grid.focusAt(index - 1)
            Keys.onRightPressed: grid.focusAt(index + 1)
            Keys.onUpPressed: grid.focusAt(index - grid.columns)
            Keys.onDownPressed: grid.focusAt(index + grid.columns)
            width: Style.space(32); height: Style.space(32); horizontalPadding: 0
            iconText: modelData; iconSize: Style.font.iconLarge
            selected: root.icon === modelData
            onClicked: { popup.close(); root.picked(modelData) }
          }
        }
      }
      Btn { visible: root.icon !== ""; iconText: Catalog.icons.close; text: "No icon"; onClicked: { popup.close(); root.picked("") } }
    }
  }
}
