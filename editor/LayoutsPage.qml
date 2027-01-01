import QtQuick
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
  readonly property bool inUse: Boolean(editor.draft && editor.model.activePreset === editor.draft.id)
  spacing: Style.space(14)

  // Which layout
  RowLayout {
    spacing: Style.space(16)
    Flow {
      Layout.fillWidth: true
      spacing: Style.space(6)
      Repeater {
        model: root.editor.model.presets || []
        Btn {
          id: chip
          required property var modelData
          readonly property bool live: root.editor.model.activePreset === modelData.id
          objectName: "layout-" + modelData.id
          bordered: true
          text: modelData.name
          iconText: live ? (root.following ? Catalog.icons.play : Catalog.icons.pin) : ""
          iconSize: Style.font.bodySmall
          selected: Boolean(root.editor.draft && root.editor.draft.id === modelData.id)
          tooltipText: (live ? "On the Touch Bar now. " : "") + (modelData.description || "")
          onClicked: { var id = modelData.id; if (!selected) root.editor.guard(() => root.editor.load(id)) }
        }
      }
      Item {
        width: add.width; height: add.height
        Btn { id: add; objectName: "newLayout"; iconText: Catalog.icons.plus; text: "New"; onClicked: addMenu.opened ? addMenu.close() : addMenu.open() }
        Menu {
          id: addMenu
          y: add.height + Style.space(2)
          items: [
            { label: "New empty layout", icon: Catalog.icons.plus, action: () => root.editor.createLayout() },
            { label: "Import from file…", icon: Catalog.icons.importFile, action: () => root.editor.importLayout() }
          ]
        }
      }
    }
    RowLayout {
      Layout.alignment: Qt.AlignTop
      spacing: Style.space(4)
      Hint { text: "Switch with apps"; wrapMode: Text.NoWrap }
      Ui.ToggleSwitch { objectName: "followApps"; checked: root.following; onToggled: root.editor.setFollowing(!root.following) }
    }
  }

  // The layout itself
  RowLayout {
    Layout.topMargin: Style.space(2)
    spacing: Style.space(8)
    ColumnLayout {
      Layout.fillWidth: true
      Layout.maximumWidth: Number.POSITIVE_INFINITY
      spacing: 0
      KeyboardField {
        objectName: "layoutName"
        Layout.fillWidth: true; Layout.maximumWidth: Style.space(460)
        Layout.leftMargin: -Style.space(8)
        horizontalPadding: Style.space(7); verticalPadding: Style.space(2)
        background.visible: activeFocus || hovered
        font.pixelSize: Style.font.display; font.bold: true
        placeholderText: "Layout name"; maximumLength: 80
        text: root.editor.draft ? root.editor.draft.name : ""
        onKeyboardEdited: root.editor.mutate(d => { d.name = text })
      }
      KeyboardField {
        objectName: "layoutDescription"
        Layout.fillWidth: true; Layout.maximumWidth: Style.space(620)
        Layout.leftMargin: -Style.space(8)
        horizontalPadding: Style.space(7); verticalPadding: Style.space(2)
        background.visible: activeFocus || hovered
        color: Util.alpha(Commons.Color.foreground, 0.66)
        placeholderText: "Add a description"; maximumLength: 300
        text: root.editor.draft ? root.editor.draft.description || "" : ""
        onKeyboardEdited: root.editor.mutate(d => { d.description = text })
      }
    }
    Btn { objectName: "undo"; iconText: Catalog.icons.undo; tooltipText: "Undo (Ctrl+Z)"; enabled: root.editor.history.length > 0; onClicked: root.editor.undo() }
    Btn { objectName: "redo"; iconText: Catalog.icons.redo; tooltipText: "Redo (Ctrl+Shift+Z)"; enabled: root.editor.future.length > 0; onClicked: root.editor.redo() }
    Item {
      implicitWidth: more.implicitWidth; implicitHeight: more.implicitHeight
      Btn { id: more; objectName: "layoutMenu"; iconText: Catalog.icons.more; tooltipText: "More"; onClicked: moreMenu.opened ? moreMenu.close() : moreMenu.open() }
      Menu {
        id: moreMenu
        objectName: "layoutMenuPopup"
        x: more.width - width; y: more.height + Style.space(2)
        items: [
          { label: "Duplicate…", icon: Catalog.icons.copy, action: () => root.editor.duplicateLayout() },
          { label: "Export to file…", icon: Catalog.icons.exportFile, action: () => root.editor.exportLayout() }
        ].concat(root.editor.dirty ? [{ label: "Discard changes", icon: Catalog.icons.undo, action: () => root.editor.reload() }] : [])
         .concat(root.editor.draftBundled ? (root.editor.draftCustomized ? [{ label: "Restore original…", icon: Catalog.icons.restore, danger: true, action: () => root.editor.resetLayout() }] : [])
                                          : [{ label: "Delete layout…", icon: Catalog.icons.trash, danger: true, action: () => root.editor.resetLayout() }])
      }
    }
    Btn {
      objectName: "tryLayout"
      visible: Boolean(root.editor.model.trialEnds) || (root.editor.dirty && root.editor.deviceReady)
      bordered: true
      text: root.editor.model.trialEnds ? "Stop trying" : "Try it"
      tooltipText: root.editor.model.trialEnds ? "Go back to the saved layout" : "Show this on the Touch Bar for 20 seconds, without saving"
      onClicked: root.editor.toggleTrial()
    }
    PrimaryButton { objectName: "saveLayout"; visible: root.editor.dirty; text: root.editor.saving ? "Saving" : "Save"; enabled: !root.editor.saving; tooltipText: "Ctrl+S"; onClicked: root.editor.save() }
    Btn {
      objectName: "useLayout"
      visible: !root.editor.dirty
      bordered: true
      enabled: !root.inUse
      iconText: root.inUse ? Catalog.icons.check : ""
      text: root.inUse ? "In use" : "Use this layout"
      tooltipText: root.inUse ? "" : "Show this layout in every app"
      onClicked: root.editor.useLayout(root.editor.draft.id)
    }
  }

  // Which page
  RowLayout {
    spacing: Style.space(4)
    Repeater {
      model: root.editor.draft ? root.editor.draft.pages.length : 0
      Btn {
        id: tab
        required property int index
        readonly property var page: root.editor.draft ? root.editor.draft.pages[index] || null : null
        readonly property bool first: Boolean(page && root.editor.draft.defaultPage === page.id)
        readonly property bool fn: Boolean(page && root.editor.draft.fnPage === page.id)
        objectName: "page-" + index
        text: page ? page.name + (fn ? "  fn" : "") : ""
        iconText: first ? Catalog.icons.home : ""
        iconSize: Style.font.body
        selected: root.editor.pageIndex === index
        tooltipText: first && fn ? "Shown first, and while you hold Fn" : first ? "Shown first" : fn ? "Shown while you hold Fn" : "Shown by a button that opens it"
        onClicked: root.editor.selectPage(index)
      }
    }
    Btn { objectName: "addPage"; iconText: Catalog.icons.plus; tooltipText: "Add a page"; enabled: Boolean(root.editor.draft && root.editor.draft.pages.length < 12); onClicked: root.editor.addPage() }
    Item { Layout.fillWidth: true }
    Item {
      implicitWidth: pageButton.implicitWidth; implicitHeight: pageButton.implicitHeight
      Btn { id: pageButton; objectName: "pageMenu"; iconText: Catalog.icons.more; text: "Page"; onClicked: pageMenu.opened ? pageMenu.close() : pageMenu.open() }
      Menu {
        id: pageMenu
        x: pageButton.width - width; y: pageButton.height + Style.space(2)
        readonly property bool first: Boolean(root.editor.page && root.editor.draft.defaultPage === root.editor.page.id)
        readonly property bool fn: Boolean(root.editor.page && root.editor.draft.fnPage === root.editor.page.id)
        items: [{ label: "Rename…", icon: Catalog.icons.pencil, action: () => root.editor.renamePage() }]
          .concat(first ? [] : [{ label: "Show this first", icon: Catalog.icons.home, action: () => root.editor.setFirstPage() }])
          .concat([{ label: fn ? "Stop showing for Fn" : "Show while holding Fn", icon: fn ? Catalog.icons.close : Catalog.icons.check, action: () => root.editor.toggleFnPage() }])
          .concat(root.editor.draft && root.editor.draft.pages.length > 1 ? [{ label: "Remove page…", icon: Catalog.icons.trash, danger: true, action: () => root.editor.removePage() }] : [])
      }
    }
  }

  TouchBar { id: bar; Layout.fillWidth: true; editor: root.editor }
  RowLayout {
    visible: bar.plan.missing > 0
    spacing: Style.space(8)
    Glyph { text: Catalog.icons.alert; color: Commons.Color.urgent }
    Txt { Layout.fillWidth: true; color: Commons.Color.urgent; text: "This is more than one page can hold. Remove a widget, or move one to another page." }
  }

  RowLayout {
    Layout.fillHeight: true
    Layout.topMargin: Style.space(4)
    spacing: Style.space(14)
    WidgetPanel { Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 6; editor: root.editor }
    WidgetShelf { Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 5; editor: root.editor }
  }
}
