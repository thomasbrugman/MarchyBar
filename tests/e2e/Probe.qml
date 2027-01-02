import QtQuick
import Quickshell.Io

// Tells the tests where things are on screen, so that they can use the real mouse
// and keyboard. Only the copy of MarchyBar that the tests install has this.
Item {
  id: root
  property string name: ""
  property Item content: null
  function walk(item, found) {
    if (!item || !item.visible || item.opacity === 0) return
    found.push(item)
    for (var child of item.children) walk(child, found)
  }
  IpcHandler {
    target: "e2e." + root.name
    // Everything visible with this objectName or text.
    function find(key: string): string {
      var top = root.content ? root.content.Window.contentItem : null, all = []
      walk(top, all)
      return JSON.stringify(all.filter(i => i.objectName === key || i.text === key).map(i => {
        var at = i.mapToItem(null, 0, 0)
        return { x: at.x, y: at.y, width: i.width, height: i.height, enabled: i.enabled, text: String(i.text || ""), selected: i.selected === true, color: String(i.color || "") }
      }))
    }
  }
}
