import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import "Catalog.js" as Catalog

// Everything that can go on the Touch Bar, one click away.
Card {
  id: root
  property var editor: null
  Txt { text: "Add to this page"; font.pixelSize: Style.font.title; font.bold: true }
  Controls.ScrollView {
    Layout.fillWidth: true
    Layout.preferredHeight: root.height - y - root.padding
    contentWidth: availableWidth
    clip: true
    GridLayout {
      width: parent.width
      columns: 2
      columnSpacing: Style.space(8); rowSpacing: Style.space(8)
      Repeater {
        model: root.editor.model.widgetTypes || []
        Btn {
          id: item
          required property string modelData
          readonly property var info: Catalog.widgets[modelData] || { name: modelData, icon: "", hint: "" }
          objectName: "add-" + modelData
          Layout.fillWidth: true
          Layout.preferredWidth: 1
          implicitHeight: Style.space(46)
          bordered: true
          onClicked: root.editor.addWidget(modelData)
          Glyph { id: icon; x: Style.space(12); width: Style.space(22); anchors.verticalCenter: parent.verticalCenter; text: item.info.icon; color: Commons.Color.accent }
          Column {
            anchors { left: icon.right; leftMargin: Style.space(12); right: parent.right; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter }
            Txt { width: parent.width; text: item.info.name; font.bold: true }
            Hint { width: parent.width; text: item.info.hint; wrapMode: Text.NoWrap }
          }
        }
      }
    }
  }
}
