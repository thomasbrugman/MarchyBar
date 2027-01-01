import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import "Catalog.js" as Catalog

// The Touch Bar: the picture the device gets, and under it one tile for each
// widget, in line with the picture. Tiles are what you click, drag and resize.
ColumnLayout {
  id: root
  property var editor: null
  readonly property var widgets: editor && editor.page ? editor.page.widgets : []
  readonly property int panel: editor ? editor.previewWidth : 2170
  readonly property var plan: Catalog.layout(widgets, panel)
  readonly property real unit: tiles.width / panel
  property int dragFrom: -1
  property int dropAt: -1
  spacing: Style.space(8)

  function targetFor(x) {
    for (var i = 0; i < plan.boxes.length; i++) if (x < (plan.boxes[i].x + plan.boxes[i].w) * unit) return i
    return plan.boxes.length - 1
  }

  Rectangle {
    Layout.fillWidth: true
    implicitHeight: Math.round(width * 60 / root.panel) + Style.space(20)
    color: "#000000"
    radius: Math.min(Style.cornerRadius, Style.space(12))
    border.width: 1; border.color: Util.alpha(Commons.Color.foreground, 0.16)
    Image {
      id: picture
      objectName: "previewImage"
      anchors { fill: parent; margins: Style.space(10) }
      fillMode: Image.PreserveAspectFit
      cache: false; smooth: true; mipmap: true; retainWhileLoading: true
      source: root.editor && root.editor.service && root.editor.service.previewPath ? "file://" + root.editor.service.previewPath + "?v=" + root.editor.service.frame : ""
    }
  }

  FocusScope {
    id: tiles
    objectName: "tiles"
    Layout.fillWidth: true
    Layout.leftMargin: Style.space(10); Layout.rightMargin: Style.space(10)
    implicitHeight: Style.space(62)
    activeFocusOnTab: true
    Keys.onPressed: event => {
      var i = root.editor.widgetIndex, move = event.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)
      if (event.key === Qt.Key_Left) move ? root.editor.moveWidget(i, i - 1) : root.editor.selectWidget(Math.max(0, i - 1))
      else if (event.key === Qt.Key_Right) move ? root.editor.moveWidget(i, i + 1) : root.editor.selectWidget(Math.min(root.widgets.length - 1, i + 1))
      else if (event.key === Qt.Key_Delete) root.editor.removeWidget()
      else return
      event.accepted = true
    }

    component Fixed: Item {
      property string label: ""
      height: tiles.height
      Rectangle { anchors.fill: parent; radius: Style.cornerRadius; color: "transparent"; border.width: 1; border.color: Util.alpha(Commons.Color.foreground, 0.08) }
      Hint { anchors.centerIn: parent; text: parent.label; opacity: 0.7 }
    }
    Fixed { visible: root.plan.escapeWidth > 0; width: root.plan.escapeWidth * root.unit; label: "Esc" }
    Fixed { x: root.plan.menuX * root.unit; width: root.plan.menuWidth * root.unit; label: "Menu" }

    Repeater {
      model: root.plan.boxes.length
      Rectangle {
        id: tile
        required property int index
        readonly property var box: root.plan.boxes[index] || { x: 0, w: 0 }
        readonly property var info: Catalog.widgetInfo(root.widgets[index])
        readonly property bool selected: root.editor.widgetIndex === index
        readonly property bool dragging: root.dragFrom === index && Math.abs(hand.offset) > 6
        objectName: "tile"
        x: box.x * root.unit + (dragging ? hand.offset : 0)
        width: box.w * root.unit; height: tiles.height
        z: dragging ? 3 : selected ? 2 : 1
        radius: Style.cornerRadius
        color: Qt.tint(Commons.Color.background, selected ? Util.alpha(Commons.Color.accent, 0.2) : Util.alpha(Commons.Color.foreground, hand.containsMouse || dragging ? 0.12 : 0.06))
        border.width: selected ? 2 : 1
        border.color: selected ? Commons.Color.accent : Util.alpha(Commons.Color.foreground, 0.14)
        opacity: dragging ? 0.9 : 1

        Column {
          anchors.centerIn: parent
          width: parent.width - Style.space(8)
          spacing: Style.space(3)
          Glyph { width: parent.width; text: tile.info.icon; color: tile.selected ? Commons.Color.accent : Commons.Color.foreground }
          Txt { visible: tile.width > Style.space(44); width: parent.width; text: tile.info.name; font.pixelSize: Style.font.bodySmall; horizontalAlignment: Text.AlignHCenter }
        }
        MouseArea {
          id: hand
          property real from: 0
          property real offset: 0
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: pressed && tile.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
          onPressed: mouse => {
            tiles.forceActiveFocus()
            if (!root.editor.selectWidget(tile.index)) { mouse.accepted = false; return }
            from = mapToItem(tiles, mouse.x, 0).x; offset = 0; root.dragFrom = tile.index
          }
          onPositionChanged: mouse => {
            if (!pressed) return
            var x = mapToItem(tiles, mouse.x, 0).x
            offset = x - from
            root.dropAt = tile.dragging ? root.targetFor(x) : -1
          }
          onReleased: {
            var to = root.dropAt, source = root.dragFrom
            offset = 0; root.dragFrom = -1; root.dropAt = -1
            if (to >= 0) root.editor.moveWidget(source, to)
          }
          onCanceled: { offset = 0; root.dragFrom = -1; root.dropAt = -1 }
        }
        // The right edge of the selected tile changes its width.
        MouseArea {
          objectName: "resizeHandle"
          visible: tile.selected && root.widgets.length > 1 && root.plan.spare > 0
          anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
          width: Style.space(10)
          cursorShape: Qt.SizeHorCursor
          preventStealing: true
          onPressed: mouse => { if (root.editor.commitFields()) root.editor.beginGesture(); else mouse.accepted = false }
          onPositionChanged: mouse => {
            var edge = mapToItem(tiles, mouse.x, 0).x / root.unit
            root.editor.gestureWidget("weight", Catalog.weightFor(root.widgets, tile.index, edge - tile.box.x, root.panel))
          }
          onReleased: root.editor.endGesture()
          onCanceled: root.editor.endGesture()
          Rectangle { anchors.centerIn: parent; width: Style.space(3); height: Style.space(20); radius: width / 2; color: Commons.Color.accent }
        }
      }
    }
    Rectangle {
      readonly property var box: root.plan.boxes[root.dropAt] || null
      visible: box !== null && root.dropAt !== root.dragFrom
      z: 4
      x: box ? (box.x + (root.dropAt > root.dragFrom ? box.w : 0)) * root.unit - width / 2 : 0
      width: Style.space(3); height: parent.height; radius: width / 2
      color: Commons.Color.accent
    }
  }
}
