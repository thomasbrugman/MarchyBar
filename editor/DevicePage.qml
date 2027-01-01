import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui as Ui
import "Catalog.js" as Catalog

Controls.ScrollView {
  id: root
  property var editor: null
  readonly property var model: editor.model
  readonly property var hardware: model.hardware || ({})
  readonly property var settings: model.settings || ({})
  readonly property string status: model.status || "starting"
  readonly property bool on: ["ready", "recovering", "locked"].includes(status)
  readonly property bool setUp: Boolean(hardware.supported && hardware.t2Kernel && hardware.broker)
  property string report: ""
  contentWidth: availableWidth
  clip: true

  component Step: RowLayout {
    id: step
    property bool done: false
    property string title: ""
    property string detail: ""
    default property alias extra: slot.data
    Layout.fillWidth: true
    spacing: Style.space(12)
    Glyph { text: step.done ? Catalog.icons.done : Catalog.icons.todo; color: step.done ? Commons.Color.accent : Util.alpha(Commons.Color.foreground, 0.5); Layout.alignment: Qt.AlignTop }
    ColumnLayout {
      Layout.fillWidth: true
      spacing: Style.space(2)
      Txt { Layout.fillWidth: true; text: step.title; font.bold: true }
      Hint { Layout.fillWidth: true; visible: text !== ""; text: step.detail }
    }
    RowLayout { id: slot }
  }

  ColumnLayout {
    width: root.availableWidth
    spacing: Style.space(14)

    Card {
      Layout.fillWidth: true
      padding: Style.space(20); spacing: Style.space(18)
      RowLayout {
        Layout.fillWidth: true
        spacing: Style.space(16)
        Glyph { text: Catalog.icons.touchbar; font.pixelSize: Style.font.displayLarge; color: root.editor.statusColor }
        ColumnLayout {
          Layout.fillWidth: true
          spacing: Style.space(2)
          Txt { text: Catalog.status(root.status).text; font.pixelSize: Style.font.heading; font.bold: true }
          Hint { Layout.fillWidth: true; font.pixelSize: Style.font.body; text: Catalog.status(root.status).detail }
        }
        Ui.ToggleSwitch {
          objectName: "deviceSwitch"
          visible: root.setUp
          checked: root.on
          busy: root.status === "starting"
          onToggled: root.editor.setDevice(!root.on)
        }
      }
      ColumnLayout {
        visible: Boolean(root.hardware.supported) && !root.setUp
        Layout.fillWidth: true
        spacing: Style.space(14)
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Util.alpha(Commons.Color.foreground, 0.1) }
        Step { done: true; title: "A Mac with a Touch Bar"; detail: Catalog.macs[root.hardware.model] || root.hardware.model || "" }
        Step { done: Boolean(root.hardware.t2Kernel); title: "The T2 kernel"; detail: root.hardware.kernelNote || root.hardware.kernel || "" }
        Step {
          id: packageStep
          done: Boolean(root.hardware.helperPackage)
          title: "The system package"
          detail: done ? "Installed" : "Gives MarchyBar safe access to the Touch Bar. An administrator installs marchybar-system once."
          Btn { visible: !packageStep.done; bordered: true; text: "Show me how"; onClicked: Qt.openUrlExternally("https://github.com/thomasbrugman/MarchyBar#install-the-protected-system-helper") }
          Btn { visible: !packageStep.done; bordered: true; text: "Check again"; onClicked: root.editor.refreshHardware() }
        }
        Step {
          id: accessStep
          done: Boolean(root.hardware.broker)
          title: "Permission to use the Touch Bar"
          detail: done ? "Granted" : "Asks for your password, then turns the Touch Bar on."
          PrimaryButton { objectName: "setUp"; visible: !accessStep.done; enabled: Boolean(root.hardware.t2Kernel && root.hardware.helperPackage && root.editor.service); text: "Set up"; onClicked: root.editor.service.setupSystem() }
        }
      }
    }

    RowLayout {
      spacing: Style.space(14)
      Card {
        visible: Boolean(root.hardware.supported)
        Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.alignment: Qt.AlignTop
        padding: Style.space(20)
        Txt { text: "Light"; font.pixelSize: Style.font.title; font.bold: true }
        Field {
          label: "Brightness"
          Ui.PanelSlider {
            id: brightness
            objectName: "brightness"
            Layout.fillWidth: true
            trackColor: Style.selectedFill; fillColor: Commons.Color.accent
            minimum: 0; maximum: 100; step: 5; integer: true
            value: Math.round((root.settings.brightness ?? 128) / 255 * 100)
            onReleased: value => root.editor.call("settings.save", { settings: { brightness: Math.round(value / 100 * 255) } })
          }
          Txt { text: Math.round(brightness.liveValue) ? Math.round(brightness.liveValue) + "%" : "Off"; horizontalAlignment: Text.AlignRight; Layout.preferredWidth: Style.space(36); Layout.alignment: Qt.AlignVCenter }
        }
        Field {
          label: "Dim after"
          Select { objectName: "dimAfter"; Layout.fillWidth: true; options: Catalog.durationOptions(root.settings.dimAfter ?? 30); modelValue: String(root.settings.dimAfter ?? 30); onChanged: value => root.editor.call("settings.save", { settings: { dimAfter: Number(value) } }) }
        }
        Field {
          label: "Turn off after"
          Select { objectName: "offAfter"; Layout.fillWidth: true; options: Catalog.durationOptions(root.settings.offAfter ?? 60); modelValue: String(root.settings.offAfter ?? 60); onChanged: value => root.editor.call("settings.save", { settings: { offAfter: Number(value) } }) }
        }
      }
      Card {
        Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.alignment: Qt.AlignTop
        padding: Style.space(20)
        Txt { text: "About"; font.pixelSize: Style.font.title; font.bold: true }
        Field { label: "Version"; Txt { Layout.fillWidth: true; Layout.alignment: Qt.AlignVCenter; text: root.editor.version || "Unknown" } Btn { objectName: "update"; bordered: true; text: "Update"; tooltipText: "Opens a terminal. Your layouts are kept."; enabled: Boolean(root.editor.service); onClicked: root.editor.updateSystem(false) } }
        Field { label: "This computer"; Txt { Layout.fillWidth: true; Layout.alignment: Qt.AlignVCenter; text: Catalog.macs[root.hardware.model] || root.hardware.model || "Unknown" } }
        Field {
          visible: !root.hardware.supported
          label: "Preview as"
          Select {
            objectName: "previewSize"; Layout.fillWidth: true
            options: [{ value: "2170", label: "Mac with Esc on the Touch Bar" }, { value: "2008", label: "Mac with an Esc key" }]
            modelValue: String(root.editor.previewWidth)
            onChanged: value => root.editor.call("settings.save", { settings: { previewWidth: Number(value) } })
          }
        }
        Field {
          label: "Problems?"
          Btn { bordered: true; text: root.report ? "Hide details" : "Show details"; onClicked: { if (root.report) root.report = ""; else root.editor.call("diagnostics", {}, (ok, data) => { if (ok) root.report = JSON.stringify(data, null, 2) }) } }
          Item { Layout.fillWidth: true }
        }
      }
    }
    Card { visible: root.report !== ""; Layout.fillWidth: true; Txt { Layout.fillWidth: true; text: root.report; wrapMode: Text.WrapAnywhere; elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall } }
  }
}
