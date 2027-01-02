import QtQuick
import qs.Commons
import qs.Ui as Ui
import "editor"
import "editor/Catalog.js" as Catalog

// The icon in the Omarchy bar. Left click opens the quick panel, or the
// setup page until setup is done. Right click opens the editor.
Ui.Panel {
  id: root
  moduleName: "io.github.thomasbrugman.marchybar"
  ipcTarget: "marchybar.panel"
  readonly property var service: bar && bar.shell ? bar.shell.serviceFor(moduleName) : null
  readonly property string status: service ? service.status : "starting"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight
  function edit(page) { close(); if (bar && bar.shell) bar.shell.summon(moduleName, JSON.stringify(page ? { page: page } : {})) }

  Ui.BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: Catalog.icons.touchbar
    dimmed: root.status === "disabled" || root.status === "available"
    active: ["setup-required", "wrong-kernel", "error"].includes(root.status)
    tooltipText: root.opened ? "" : "Touch Bar · " + Catalog.status(root.status).text
    onPressed: code => { if (code === Qt.RightButton) root.edit(""); else if (code === Qt.LeftButton) { if (root.status === "setup-required") root.edit("device"); else root.toggle() } }
  }
  Ui.KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(300))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)
    content: QuickPanel {
      anchors.fill: parent
      service: root.service
      onEditRequested: page => root.edit(page)
      onCloseRequested: root.close()
      onTabRequested: direction => root.switchPanel(direction)
    }
  }
}
