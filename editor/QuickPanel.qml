import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui as Ui
import "Catalog.js" as Catalog

// The everyday controls: on or off, brightness, and which layout shows.
Ui.PanelKeyCatcher {
  id: root
  property var service: null
  readonly property var model: service ? service.snapshot : ({})
  readonly property var settings: model.settings || ({})
  readonly property var hardware: model.hardware || ({})
  readonly property string status: service && service.status || model.status || "starting"
  readonly property bool following: Boolean(settings.automatic && !settings.pinnedPreset)
  readonly property bool setUp: Boolean(hardware.supported && hardware.t2Kernel && hardware.broker)
  readonly property var rows: [{ id: "", name: "Switch with apps" }].concat(model.presets || [])
  property int cursor: -1
  signal editRequested(string page)
  readonly property string shows: {
    var live = (model.presets || []).find(p => p.id === model.activePreset)
    return !live ? "" : following ? "Showing " + live.name : live.name + " in every app"
  }
  function choose(index) {
    if (index < 0 || index >= rows.length) return
    if (rows[index].id) service.request("preset.apply", { id: rows[index].id }); else service.request("automatic", {})
  }
  implicitHeight: column.implicitHeight
  onMoveRequested: (dx, dy) => { if (dy) { cursor = Math.max(0, Math.min(rows.length - 1, cursor + dy)); list.positionViewAtIndex(cursor, ListView.Contain) } }
  onActivateRequested: choose(cursor)
  onReturnRequested: choose(cursor)
  onVisibleChanged: cursor = -1

  ColumnLayout {
    id: column
    anchors { left: parent.left; right: parent.right; top: parent.top }
    spacing: Style.space(12)

    RowLayout {
      spacing: Style.space(12)
      Glyph { text: Catalog.icons.touchbar; font.pixelSize: Style.font.display }
      ColumnLayout {
        Layout.fillWidth: true
        spacing: Style.space(2)
        Txt { text: "Touch Bar"; font.pixelSize: Style.font.title; font.bold: true }
        Hint { Layout.fillWidth: true; text: root.status === "ready" && root.shows || Catalog.status(root.status).text; wrapMode: Text.NoWrap }
      }
      Ui.ToggleSwitch {
        objectName: "quickSwitch"
        visible: root.setUp
        busy: root.status === "starting"
        checked: ["ready", "recovering", "locked"].includes(root.status)
        onToggled: root.service.request(checked ? "hardware.disable" : "hardware.enable", {})
      }
    }

    PrimaryButton { objectName: "quickSetup"; visible: root.status === "setup-required" || Boolean(root.hardware.supported) && !root.setUp; Layout.fillWidth: true; text: "Finish setup"; onClicked: root.editRequested("device") }

    RowLayout {
      visible: root.setUp
      spacing: Style.space(10)
      Glyph { text: Catalog.icons.brightness; font.pixelSize: Style.font.icon }
      Ui.PanelSlider {
        id: slider
        objectName: "quickBrightness"
        Layout.fillWidth: true
        trackColor: Style.selectedFill; fillColor: Commons.Color.accent
        minimum: 0; maximum: 100; step: 5; integer: true
        value: Math.round((root.settings.brightness ?? 128) / 255 * 100)
        onReleased: value => root.service.request("settings.save", { settings: { brightness: Math.round(value / 100 * 255) } })
      }
      Hint { Layout.preferredWidth: Style.space(32); horizontalAlignment: Text.AlignRight; text: Math.round(slider.liveValue) ? Math.round(slider.liveValue) + "%" : "Off" }
    }

    Ui.PanelSeparator { Layout.fillWidth: true }

    ListView {
      id: list
      Layout.fillWidth: true
      implicitHeight: Math.min(contentHeight, Style.space(320))
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      model: root.rows.length
      delegate: Ui.Button {
        id: row
        required property int index
        readonly property var entry: root.rows[index] || ({ id: "", name: "" })
        readonly property bool live: entry.id !== "" && root.model.activePreset === entry.id
        objectName: "quick-" + (entry.id || "auto")
        width: ListView.view.width
        leftAlign: true
        text: entry.name
        iconText: entry.id ? (!root.following && live ? Catalog.icons.pin : Catalog.icons.layouts) : Catalog.icons.apps
        selected: entry.id ? !root.following && live : root.following
        hasCursor: root.cursor === index
        onClicked: root.choose(index)
        Hint { visible: root.following && row.live; anchors { right: parent.right; rightMargin: Style.space(10); verticalCenter: parent.verticalCenter } text: "now" }
      }
    }

    Ui.PanelSeparator { Layout.fillWidth: true }
    Ui.Button { objectName: "quickEdit"; Layout.fillWidth: true; leftAlign: true; iconText: Catalog.icons.pencil; text: "Edit layouts"; onClicked: root.editRequested("layouts") }
  }
}
