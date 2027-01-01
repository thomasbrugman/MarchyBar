import QtQuick
import QtQuick.Controls as Controls
import qs.Commons
import qs.Commons as Commons
import ".."
import "Catalog.js" as Catalog

// Pick one of many, with a filter. Omarchy's SearchableDropdown filters through an
// editable TextInput, which reads the clipboard on Qt 6.12 (see KeyboardField).
// `options`: [{ value, label, detail }].
Item {
  id: root
  property var options: []
  property string modelValue: ""
  readonly property string value: modelValue
  property string display: ""
  property string placeholder: "Search"
  property var shown: options
  signal changed(string value)
  function open() { popup.open() }
  function labelFor(v) { var o = options.find(o => o.value === v); return o ? o.label : v }
  function filter(text) {
    var q = text.trim().toLowerCase()
    shown = q ? options.filter(o => (o.label + " " + (o.detail || "")).toLowerCase().indexOf(q) >= 0) : options
    list.currentIndex = q ? 0 : Math.max(0, shown.findIndex(o => o.value === root.modelValue))
  }
  function choose(index) {
    var o = shown[index]
    if (!o) return
    popup.close()
    root.changed(o.value)
  }
  implicitWidth: Style.space(220)
  implicitHeight: trigger.implicitHeight
  Btn {
    id: trigger
    anchors { left: parent.left; right: parent.right }
    implicitHeight: Style.spacing.controlHeight
    bordered: true; leftAlign: true
    text: root.display || root.labelFor(root.modelValue) || root.placeholder
    onClicked: popup.opened ? popup.close() : popup.open()
    Glyph { anchors { right: parent.right; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter } text: Catalog.icons.down; font.pixelSize: Style.font.body }
  }
  Controls.Popup {
    id: popup
    y: trigger.height + Style.space(2)
    width: Math.max(trigger.width, Style.space(240))
    padding: Style.space(6)
    focus: true
    closePolicy: Controls.Popup.CloseOnPressOutsideParent | Controls.Popup.CloseOnEscape
    background: Rectangle { color: Commons.Color.popups.background; border.color: Util.alpha(Commons.Color.foreground, 0.22); border.width: 1; radius: Style.cornerRadius }
    onOpened: { search.text = ""; root.filter(""); list.positionViewAtIndex(list.currentIndex, ListView.Center); search.forceActiveFocus() }
    contentItem: Column {
      spacing: Style.space(6)
      KeyboardField {
        id: search
        width: parent.width
        placeholderText: root.placeholder
        onKeyboardEdited: root.filter(text)
        onAccepted: root.choose(list.currentIndex)
        Keys.onDownPressed: list.incrementCurrentIndex()
        Keys.onUpPressed: list.decrementCurrentIndex()
      }
      ListView {
        id: list
        width: parent.width
        height: Math.min(contentHeight, Style.space(232))
        clip: true
        model: root.shown
        highlightMoveDuration: 0
        boundsBehavior: Flickable.StopAtBounds
        delegate: Rectangle {
          id: row
          required property var modelData
          required property int index
          width: ListView.view.width; height: Style.spacing.popupRowHeight
          radius: Style.cornerRadius
          color: ListView.isCurrentItem ? Style.selectedFill : "transparent"
          Txt { id: name; anchors { left: parent.left; leftMargin: Style.space(8); verticalCenter: parent.verticalCenter } width: Math.min(implicitWidth, parent.width - detail.width - Style.space(24)); text: row.modelData.label }
          Hint { id: detail; anchors { right: parent.right; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter } text: row.modelData.detail || ""; wrapMode: Text.NoWrap }
          MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onPositionChanged: list.currentIndex = row.index; onClicked: root.choose(row.index) }
        }
      }
      Hint { visible: root.shown.length === 0; width: parent.width; text: "No matches"; horizontalAlignment: Text.AlignHCenter }
    }
  }
}
