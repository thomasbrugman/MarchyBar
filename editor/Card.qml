import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons

Rectangle {
  id: root
  property real padding: Style.space(16)
  property real spacing: Style.space(12)
  default property alias content: column.data
  color: Util.alpha(Commons.Color.foreground, 0.035)
  border.color: Util.alpha(Commons.Color.foreground, 0.1)
  border.width: 1
  radius: Style.cornerRadius
  implicitWidth: column.implicitWidth + padding * 2
  implicitHeight: column.implicitHeight + padding * 2
  ColumnLayout {
    id: column
    anchors { left: parent.left; right: parent.right; top: parent.top; margins: root.padding }
    spacing: root.spacing
  }
}
