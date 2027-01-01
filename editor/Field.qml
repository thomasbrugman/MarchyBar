import QtQuick
import QtQuick.Layouts
import qs.Commons

// A label with its control to the right, lined up with the rows around it.
RowLayout {
  id: root
  property string label: ""
  property real labelWidth: Style.space(112)
  spacing: Style.space(12)
  Layout.fillWidth: true
  Hint {
    text: root.label
    Layout.preferredWidth: root.labelWidth
    Layout.alignment: Qt.AlignTop
    Layout.topMargin: Math.round((Style.spacing.controlHeight - implicitHeight) / 2)
  }
}
