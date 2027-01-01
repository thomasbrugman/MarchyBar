import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui as Ui
import ".."
import "Catalog.js" as Catalog

ColumnLayout {
  id: root
  property var editor: null
  readonly property var settings: editor.model.settings || ({})
  readonly property bool following: Boolean(settings.automatic && !settings.pinnedPreset)
  spacing: Style.space(14)

  RowLayout {
    spacing: Style.space(8)
    ColumnLayout {
      Layout.fillWidth: true
      spacing: Style.space(2)
      Txt { text: "Switch with apps"; font.pixelSize: Style.font.display; font.bold: true }
      Hint { Layout.fillWidth: true; font.pixelSize: Style.font.body; text: "The Touch Bar changes with the app you use. If several rows match, the top one wins." }
    }
    Btn { objectName: "discardRules"; visible: root.editor.rulesDirty; text: "Discard"; onClicked: root.editor.loadRules() }
    PrimaryButton { objectName: "saveRules"; visible: root.editor.rulesDirty; text: root.editor.savingRules ? "Saving" : "Save"; enabled: !root.editor.savingRules; tooltipText: "Ctrl+S"; onClicked: root.editor.saveRules() }
  }

  Card {
    visible: !root.following
    Layout.fillWidth: true
    color: Util.alpha(Commons.Color.accent, 0.1); border.color: Util.alpha(Commons.Color.accent, 0.4)
    padding: Style.space(10)
    RowLayout {
      spacing: Style.space(10)
      Glyph { text: Catalog.icons.pin; color: Commons.Color.accent }
      Txt { Layout.fillWidth: true; text: "Paused: " + root.editor.presetName(root.settings.pinnedPreset || root.settings.defaultPreset) + " shows in every app." }
      Btn { bordered: true; text: "Switch with apps"; onClicked: root.editor.setFollowing(true) }
    }
  }

  Controls.ScrollView {
    Layout.fillWidth: true; Layout.fillHeight: true
    contentWidth: availableWidth
    clip: true
    ColumnLayout {
      width: parent.width
      spacing: Style.space(8)
      opacity: root.following ? 1 : 0.6

      Repeater {
        model: root.editor.ruleDraft
        Card {
          id: row
          required property var modelData
          required property int index
          property bool titled: Boolean(modelData.title)
          objectName: "rule"
          Layout.fillWidth: true
          padding: Style.space(10)
          RowLayout {
            Layout.fillWidth: true
            spacing: Style.space(10)
            Ui.ToggleSwitch { checked: row.modelData.enabled; onToggled: root.editor.editRule(row.index, "enabled", !row.modelData.enabled) }
            RowLayout {
              opacity: row.modelData.enabled ? 1 : 0.5
              spacing: Style.space(10)
              AppPicker {
                objectName: "ruleApp"
                Layout.fillWidth: true; Layout.preferredWidth: 1
                placeholder: "Search apps"
                options: root.editor.appOptions(row.modelData)
                modelValue: row.modelData.app
                display: Catalog.appLabel(row.modelData, root.editor.appCatalog)
                onChanged: value => root.editor.setRuleApp(row.index, value)
              }
              KeyboardField {
                objectName: "ruleTitle"
                visible: row.titled
                Layout.fillWidth: true; Layout.preferredWidth: 1
                placeholderText: "Window title contains"; maximumLength: 160
                text: row.modelData.title
                onKeyboardEdited: root.editor.editRuleText(row.modelData.id, "title", text)
              }
              Hint { text: "shows"; wrapMode: Text.NoWrap }
              Select { objectName: "rulePreset"; Layout.preferredWidth: Style.space(200); options: root.editor.presetOptions; modelValue: row.modelData.preset; onChanged: value => root.editor.editRule(row.index, "preset", value) }
            }
            RowLayout {
              spacing: 0
              Btn { objectName: "titleFilter"; iconText: Catalog.icons.filter; selected: row.titled; tooltipText: row.titled ? "Match any window" : "Only match some windows"
                onClicked: { if (row.titled) root.editor.editRule(row.index, "title", ""); row.titled = !row.titled } }
              Btn { iconText: Catalog.icons.up; tooltipText: "Move up"; enabled: row.index > 0; onClicked: root.editor.moveRule(row.index, -1) }
              Btn { iconText: Catalog.icons.down; tooltipText: "Move down"; enabled: row.index < root.editor.ruleDraft.length - 1; onClicked: root.editor.moveRule(row.index, 1) }
              Btn { iconText: Catalog.icons.trash; tooltipText: "Remove"; onClicked: root.editor.removeRule(row.index) }
            }
          }
        }
      }
      Btn { objectName: "addRule"; iconText: Catalog.icons.plus; text: "Add an app"; bordered: true; onClicked: root.editor.addRule() }

      Card {
        Layout.fillWidth: true
        Layout.topMargin: Style.space(8)
        padding: Style.space(10)
        RowLayout {
          Layout.fillWidth: true
          spacing: Style.space(10)
          Txt { Layout.fillWidth: true; Layout.leftMargin: Style.space(6); text: root.editor.ruleDraft.length ? "Every other app" : "Every app" }
          Hint { text: "shows"; wrapMode: Text.NoWrap }
          Select {
            id: fallback
            objectName: "defaultPreset"
            property bool pending: false
            Layout.preferredWidth: Style.space(200)
            enabled: !pending
            options: root.editor.presetOptions
            modelValue: root.settings.defaultPreset || "everyday"
            onChanged: value => { pending = true; root.editor.call("settings.save", { settings: { defaultPreset: value } }, () => { fallback.pending = false; fallback.syncValue() }) }
          }
        }
      }
    }
  }
}
