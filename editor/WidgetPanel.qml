import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui as Ui
import ".."
import "Catalog.js" as Catalog

// Settings for the selected widget.
Card {
  id: root
  property var editor: null
  readonly property var widget: editor ? editor.widget : null
  readonly property bool isButton: Boolean(widget && widget.type === "button")
  readonly property bool isSlider: Boolean(widget && widget.type === "slider")
  readonly property var info: Catalog.widgetInfo(widget)

  RowLayout {
    Layout.fillWidth: true
    spacing: Style.space(4)
    Glyph { text: root.widget ? (Catalog.widgets[root.widget.type] || {}).icon || "" : ""; color: Commons.Color.accent; Layout.rightMargin: Style.space(6) }
    Txt { Layout.fillWidth: true; text: root.widget ? (Catalog.widgets[root.widget.type] || {}).name || "" : ""; font.pixelSize: Style.font.title; font.bold: true }
    Btn { objectName: "moveLeft"; iconText: Catalog.icons.left; tooltipText: "Move left"; enabled: root.editor.widgetIndex > 0; onClicked: root.editor.moveWidget(root.editor.widgetIndex, root.editor.widgetIndex - 1) }
    Btn { objectName: "moveRight"; iconText: Catalog.icons.right; tooltipText: "Move right"; enabled: Boolean(root.editor.page && root.editor.widgetIndex < root.editor.page.widgets.length - 1); onClicked: root.editor.moveWidget(root.editor.widgetIndex, root.editor.widgetIndex + 1) }
    Btn { iconText: Catalog.icons.copy; tooltipText: "Duplicate"; onClicked: root.editor.duplicateWidget() }
    Btn { objectName: "removeWidget"; iconText: Catalog.icons.trash; tooltipText: "Remove"; enabled: Boolean(root.editor.page && root.editor.page.widgets.length > 1); onClicked: root.editor.removeWidget() }
  }

  Controls.ScrollView {
    Layout.fillWidth: true
    Layout.preferredHeight: root.height - y - root.padding
    contentWidth: availableWidth
    clip: true
    ColumnLayout {
      width: parent.width
      spacing: Style.space(12)

      Hint { visible: text !== ""; Layout.fillWidth: true; text: root.widget ? (Catalog.widgets[root.widget.type] || {}).about || "" : ""; font.pixelSize: Style.font.body }

      Field {
        visible: root.isButton
        label: "Label"
        KeyboardField { Layout.fillWidth: true; placeholderText: "Button label"; maximumLength: 80; text: root.isButton ? root.widget.label || "" : ""; onKeyboardEdited: root.editor.changeWidget("label", text) }
        IconPicker { icon: root.isButton ? root.widget.icon || "" : ""; onPicked: icon => root.editor.changeWidget("icon", icon || undefined) }
      }
      Field {
        visible: root.isButton
        label: "When tapped"
        ActionEditor { Layout.fillWidth: true; editor: root.editor; action: root.isButton ? root.widget.action : null; onEdited: action => root.editor.changeWidget("action", action) }
      }
      Field {
        visible: root.isButton
        label: "When held"
        ActionEditor { Layout.fillWidth: true; optional: true; editor: root.editor; action: root.isButton && root.widget.holdAction ? root.widget.holdAction : null; onEdited: action => root.editor.changeWidget("holdAction", action || undefined) }
      }
      Field {
        visible: root.isSlider
        label: "Controls"
        Flow {
          Layout.fillWidth: true
          spacing: Style.space(6)
          Repeater {
            model: root.editor.model.channels || []
            Btn {
              required property string modelData
              objectName: "channel-" + modelData
              bordered: true
              iconText: (Catalog.channels[modelData] || {}).icon || ""; text: (Catalog.channels[modelData] || {}).name || modelData
              selected: root.isSlider && root.widget.channel === modelData
              onClicked: root.editor.setChannel(modelData)
            }
          }
        }
      }
      Field {
        label: "Width"
        Ui.PanelSlider {
          objectName: "widthSlider"
          Layout.fillWidth: true
          Layout.maximumWidth: Style.space(280)
          trackColor: Style.selectedFill; fillColor: Commons.Color.accent
          minimum: 0.25; maximum: Math.max(6, root.widget ? root.widget.weight : 6); step: 0.25
          value: root.widget ? root.widget.weight : 1
          onMoved: value => { if (!root.editor.gestureActive && !root.editor.beginGesture()) return; root.editor.gestureWidget("weight", Math.round(value * 4) / 4) }
          onReleased: root.editor.endGesture()
        }
        Hint { Layout.fillWidth: true; text: "Or drag its edge"; wrapMode: Text.NoWrap }
      }
    }
  }
}
