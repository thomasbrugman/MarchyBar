pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import Quickshell
import qs.Ui as Ui
import qs.Commons

Item {
  id: root
  property var shell: null
  property var manifest: null
  property string omarchyPath: ""
  property var pluginRegistry: null
  property var barWidgetRegistry: null
  property var service: shell ? shell.serviceFor("io.github.thomasbrugman.marchybar") : null
  readonly property var model: service ? service.snapshot : ({presets: [], rules: [], settings: {}, data: {}, hardware: {}})
  property bool opened: false
  property int tab: 0
  property var draft: null
  property string savedDraft: ""
  property string editRevision: ""
  property int draftGeneration: 0
  property bool saving: false
  property var pendingFields: []
  property int pageIndex: 0
  property int widgetIndex: 0
  property var history: []
  property var future: []
  readonly property alias brightnessEditor: brightnessField
  readonly property alias widgetTypeSelector: addType
  property var boxes: []
  readonly property string previewContext: draft ? draftGeneration + ":" + pageIndex + ":" + previewWidth + ":" + JSON.stringify(draft) : ""
  property int previewGeneration: 0
  property int previewWidth: 2170
  property string previewError: ""
  property var ruleDraft: []
  property string rulesBaseline: "[]"
  property string rulesRevision: ""
  property int rulesGeneration: 0
  property bool savingRules: false
  property var ruleTextEdits: ({})
  readonly property var editedRules: ruleDraft.map(r => Object.assign({}, r, ruleTextEdits[r.id] || {}))
  property string notice: ""
  property var confirmAction: null
  property string confirmTitle: ""
  property string confirmText: ""
  property bool promptVisible: false
  property string promptTitle: ""
  property string promptValue: ""
  property var promptAction: null
  property bool exporting: false
  property var appCatalog: []
  readonly property string customAppPattern: "__custom__"
  property string confirmLabel: "Confirm"
  readonly property bool modalActive: Boolean(confirmAction) || promptVisible
  property var previousFocus: null
  readonly property bool dirty: draft && (pendingFields.length > 0 || JSON.stringify(draft) !== savedDraft)
  readonly property bool rulesDirty: JSON.stringify(editedRules) !== rulesBaseline
  readonly property var page: draft && draft.pages[pageIndex] ? draft.pages[pageIndex] : null
  readonly property var widget: page && page.widgets[widgetIndex] ? page.widgets[widgetIndex] : null
  readonly property var presetOptions: (model.presets || []).map(p => ({value:p.id, label:p.name}))
  readonly property var pageOptions: draft ? draft.pages.map(p => ({value:p.id,label:p.name})) : []
  readonly property bool draftBundled: Boolean(draft && (model.presets || []).some(p => p.id === draft.id && p.bundled))
  readonly property color surface: Qt.tint(Color.background, Qt.rgba(Color.foreground.r, Color.foreground.g, Color.foreground.b, 0.05))
  readonly property color hairline: Qt.rgba(Color.foreground.r, Color.foreground.g, Color.foreground.b, 0.13)
  readonly property color accentSoft: Qt.rgba(Color.accent.r, Color.accent.g, Color.accent.b, 0.16)
  readonly property color accentLine: Qt.rgba(Color.accent.r, Color.accent.g, Color.accent.b, 0.5)
  readonly property color urgentSoft: Qt.rgba(Color.urgent.r, Color.urgent.g, Color.urgent.b, 0.16)
  readonly property color urgentLine: Qt.rgba(Color.urgent.r, Color.urgent.g, Color.urgent.b, 0.5)
  readonly property bool statusOk: root.model.status === "ready"
  readonly property bool statusWarn: root.model.status === "error" || root.model.status === "wrong-kernel"
  readonly property bool statusSetup: root.model.status === "setup-required"
  readonly property color statusColor: statusOk || statusSetup ? Color.accent : (statusWarn ? Color.urgent : Color.muted)
  readonly property color statusFill: statusOk || statusSetup ? accentSoft : (statusWarn ? urgentSoft : surface)
  readonly property color statusBorder: statusOk || statusSetup ? accentLine : (statusWarn ? urgentLine : hairline)
  readonly property string statusText: statusOk ? "Touch Bar connected" : statusSetup ? "Touch Bar not set up" : (({starting:"Starting…", "preview-only":"Preview mode", preview:"Preview mode", available:"Preview mode", "wrong-kernel":"Wrong kernel", disabled:"Touch Bar disabled", recovering:"Reconnecting…", error:"Needs attention", locked:"Desktop locked"})[root.model.status] || root.model.hardware.kernelNote || "Starting…")
  readonly property string alertMessage: (root.service && root.service.error) || root.model.error || root.notice || ""
  readonly property bool alertUrgent: Boolean((root.service && root.service.error) || root.model.error)
  // A SettingNumber being edited owns Escape, so the window shortcut must stand
  // down; this also works on Qt versions where ShortcutOverride arrives late.
  readonly property bool editingSetting: brightnessField.editing || dimAfterField.editing || offAfterField.editing

  component Label: Text {
    textFormat: Text.PlainText
    color: Color.foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    wrapMode: Text.WordWrap
  }
  component Hint: Label { color: Color.muted; font.pixelSize: Style.font.bodySmall }
  component Button: Ui.Button { focusable: true }
  component Dropdown: Ui.Dropdown {
    id: dropdown
    property string modelValue: ""
    function syncValue() { value = Qt.binding(() => dropdown.modelValue) }
    // A rejected selection may leave modelValue unchanged, so explicitly resync.
    onChanged: Qt.callLater(syncValue)
    // The host control assigns value before emitting changed, removing a plain binding.
    Binding { target: dropdown; property: "value"; value: dropdown.modelValue; restoreMode: Binding.RestoreNone }
  }
  component DraftField: KeyboardField {
    id: field
    property var applyValue
    property bool pendingEdit: false
    function clearEdit() { pendingEdit = false; root.pendingFields = root.pendingFields.filter(f => f !== field) }
    function commitEdit() {
      if (!pendingEdit) return true
      if (!acceptableInput) { root.notice = "Complete the highlighted field before saving"; forceActiveFocus(); return false }
      try { applyValue(text) } catch (e) { root.notice = String(e); forceActiveFocus(); return false }
      clearEdit(); return true
    }
    onKeyboardEdited: { if (!pendingEdit) { pendingEdit = true; root.pendingFields = root.pendingFields.concat([field]) } }
    onEditingFinished: commitEdit()
    Component.onDestruction: clearEdit()
  }
  component Card: Rectangle {
    id: card
    property real padding: 12
    property real spacing: 10
    default property alias content: contentLayout.data
    color: root.surface
    border.color: root.hairline
    border.width: 1
    radius: Style.cornerRadius
    implicitWidth: contentLayout.implicitWidth + padding * 2
    implicitHeight: contentLayout.implicitHeight + padding * 2
    ColumnLayout { id: contentLayout; anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: card.padding; spacing: card.spacing }
  }
  function copy(v) { return JSON.parse(JSON.stringify(v)) }
  function widgetGlyph(type) {
    return ({button:"▭", slider:"◐", media:"▶", workspaces:"▦", clock:"◷", battery:"▮", cpu:"◈", memory:"▤", app:"▣", spacer:"⋯"})[type] || "•"
  }
  function widgetTypeName(type) {
    return ({button:"Button", slider:"Slider", media:"Media controls", workspaces:"Workspaces", clock:"Clock", battery:"Battery", cpu:"CPU", memory:"Memory", app:"Focused app", spacer:"Spacer"})[type] || String(type || "")
  }
  function actionTypeName(type) {
    return ({key:"Press a key", media:"Media control", workspace:"Switch workspace", launch:"Open an app", command:"Run a command (advanced)", preset:"Switch preset", page:"Switch page"})[type] || String(type || "")
  }
  function modelName(model) {
    return ({
      "MacBookPro15,1": "MacBook Pro (15-inch, 2018)",
      "MacBookPro15,2": "MacBook Pro (13-inch, 2018)",
      "MacBookPro15,3": "MacBook Pro (15-inch, 2019)",
      "MacBookPro15,4": "MacBook Pro (13-inch, 2019)",
      "MacBookPro16,1": "MacBook Pro (16-inch, 2019)",
      "MacBookPro16,2": "MacBook Pro (13-inch, 2020, four ports)",
      "MacBookPro16,3": "MacBook Pro (13-inch, 2020, two ports)",
      "MacBookPro16,4": "MacBook Pro (16-inch, 2019, 5600M)"
    })[model] || model || ""
  }
  function call(method, params, callback, revision) { if (service) service.request(method, params, callback, revision) }
  function refreshApps() {
    if (!service) return
    service.request("apps.list", {}, function(ok, data) {
      if (ok && data && Array.isArray(data.apps)) root.appCatalog = data.apps
    })
  }
  function appPatternLabel(pattern) {
    var text = String(pattern || "")
    if (!text || text === "*") return "Any app"
    if (text.indexOf("|") >= 0) return "Several apps"
    var clean = text.replace(/^\*+/, "").replace(/\*+$/, "")
    return clean || text
  }
  function appOptions(current) {
    var list = [], seen = ({})
    for (var i = 0; i < (root.appCatalog || []).length; i++) {
      var app = root.appCatalog[i]
      if (!app || !app.pattern) continue
      var key = String(app.pattern).toLowerCase()
      if (seen[key]) continue
      seen[key] = true
      list.push({ value: app.pattern, label: app.name || app.pattern })
    }
    if (current && !seen[String(current).toLowerCase()]) list.unshift({ value: current, label: root.appPatternLabel(current) })
    list.push({ value: "*", label: "Any app" })
    list.push({ value: root.customAppPattern, label: "Custom pattern…" })
    return list
  }
  function open(payload) {
    opened = true; window.visible = true; presentTimer.restart()
    if (service) { service.editorOpen = true; service.heartbeat() }
    if (!draft && model.presets.length) load(model.activePreset || model.presets[0].id)
    if (!rulesDirty) loadRules()
    if (model.settings && [2008, 2170].includes(model.settings.previewWidth)) previewWidth = model.settings.previewWidth
    refreshApps()
  }
  function close() {
    guard(function() {
      root.opened = false; window.visible = false
      presentTimer.stop()
      if (root.service) { root.service.editorOpen = false; root.service.heartbeat() }
      root.call("preview.close", {})
    })
  }
  function guard(action) {
    if (dirty || rulesDirty) confirm("Discard unsaved changes?", "Your saved presets and app rules will stay as they are.", function() { root.clearFields(); root.draftGeneration++; root.draft = null; root.savedDraft = ""; root.loadRules(); action() }, "Discard changes")
    else action()
  }
  function updateSystem(withOmarchy) {
    guard(function() {
      root.confirm("Update " + (withOmarchy ? "MarchyBar and Omarchy?" : "MarchyBar?"),
        "Updates run in a terminal and may restart the shell, closing this editor. Saved presets and the Touch Bar enabled setting are preserved.",
        function() { root.close(); root.service.updateSystem(withOmarchy) }, "Update")
    })
  }
  function confirm(title, text, action, acceptText) { if (!modalActive) previousFocus = window.contentItem.Window.window ? window.contentItem.Window.window.activeFocusItem : null; confirmTitle = title; confirmText = text; confirmAction = action; confirmLabel = acceptText || "Confirm" }
  function prompt(title, value, action) { if (!modalActive) previousFocus = window.contentItem.Window.window ? window.contentItem.Window.window.activeFocusItem : null; promptTitle = title; promptValue = value; promptAction = action; promptVisible = true; Qt.callLater(() => promptField.forceActiveFocus()) }
  function clearFields() { for (var field of pendingFields.slice()) field.clearEdit() }
  function commitFields() {
    for (var field of pendingFields.slice()) if (!field.commitEdit()) return false
    return true
  }
  function selectWidget(index) { if (!commitFields()) return false; widgetIndex = index; return true }
  function selectPage(index) { if (!commitFields()) return false; pageIndex = index; widgetIndex = 0; return true }
  function load(id) {
    var p = model.presets.find(p => p.id === id)
    if (!p) return
    clearFields(); draftGeneration++
    draft = copy(p); delete draft.bundled; delete draft.customized
    savedDraft = JSON.stringify(draft); editRevision = model.revision || ""
    pageIndex = 0; widgetIndex = 0; history = []; future = []; previewError = ""; previewTimer.restart()
  }
  function mutate(fn) {
    if (!draft) return
    var d = copy(draft)
    fn(d)
    var stack = history.slice(-49); stack.push(copy(draft)); history = stack; future = []; draft = d
    previewTimer.restart()
  }
  function changeWidget(key, value) { if (widget && JSON.stringify(widget[key]) !== JSON.stringify(value)) mutate(d => { d.pages[pageIndex].widgets[widgetIndex][key] = value }) }
  function moveWidget(from, to) {
    if (!page || !Number.isInteger(from) || !Number.isInteger(to) || from < 0 || from >= page.widgets.length || to < 0 || to >= page.widgets.length || from === to) return
    if (!commitFields()) return
    mutate(d => { var w = d.pages[pageIndex].widgets.splice(from,1)[0]; d.pages[pageIndex].widgets.splice(to,0,w) }); widgetIndex = to
  }
  function undo() { if (!commitFields() || !history.length) return; var h = history.slice(); var f = future.slice(); f.push(copy(draft)); draft = h.pop(); history = h; future = f; pageIndex = Math.min(pageIndex,draft.pages.length-1); widgetIndex = 0; previewTimer.restart() }
  function redo() { if (!commitFields() || !future.length) return; var f = future.slice(); var h = history.slice(); h.push(copy(draft)); draft = f.pop(); future = f; history = h; pageIndex = Math.min(pageIndex,draft.pages.length-1); widgetIndex = 0; previewTimer.restart() }
  function save() {
    if (modalActive || saving || !draft) return
    if (!commitFields()) return
    var submitted = copy(draft), generation = draftGeneration
    saving = true
    call("preset.save", {preset:submitted}, function(ok, data) {
      root.saving = false
      if (ok && generation === root.draftGeneration) { root.savedDraft = JSON.stringify(submitted); root.editRevision = root.model.revision; root.notice = "Preset saved" }
    }, editRevision)
  }
  function preview() {
    if (!opened || !draft || !page) return
    var context = previewContext, generation = previewGeneration
    call("preview", {preset:draft,page:page.id,width:previewWidth}, function(ok,data) {
      if (context !== root.previewContext || generation !== root.previewGeneration || !root.opened) return
      if (ok) { root.boxes = data.boxes; root.previewError = "" } else root.previewError = data
    })
  }
  function addWidget(type) {
    if (!commitFields()) return
    var w = {id:"widget-"+Date.now(),type:type,label:type[0].toUpperCase()+type.slice(1),weight:["slider","media","workspaces"].includes(type)?2:1}
    if (type === "button") w.action = {type:"key",key:"Return",modifiers:[]}
    if (type === "slider") { w.channel = "volume"; w.label = "Volume" }
    mutate(d => d.pages[pageIndex].widgets.push(w)); widgetIndex = page.widgets.length-1
  }
  function loadRules() { rulesGeneration++; ruleTextEdits = ({}); ruleDraft = copy(model.rules || []); rulesBaseline = JSON.stringify(ruleDraft); rulesRevision = model.revision || "" }
  function editRuleText(id, key, value) { var edits = copy(ruleTextEdits); if (!edits[id]) edits[id] = {}; edits[id][key] = value; ruleTextEdits = edits }
  function editRule(index, key, value) { var r = copy(editedRules); r[index][key] = value; ruleTextEdits = ({}); ruleDraft = r }
  function moveRule(index, delta) { var r=copy(editedRules), to=index+delta; if(to<0||to>=r.length)return; r.splice(to,0,r.splice(index,1)[0]);ruleTextEdits=({});ruleDraft=r }
  function saveRules() {
    if (savingRules || modalActive) return
    var submitted = copy(editedRules), generation = rulesGeneration
    savingRules = true
    call("rules.save", {rules:submitted}, function(ok) {
      root.savingRules = false
      if (ok && generation === root.rulesGeneration) { root.rulesBaseline = JSON.stringify(submitted); root.rulesRevision = root.model.revision; root.notice = "App rules saved" }
    }, rulesRevision)
  }
  function defaultAction(type) {
    return ({key:{type:"key",key:"Return",modifiers:[]},media:{type:"media",command:"play-pause"},workspace:{type:"workspace",workspace:1},launch:{type:"launch",desktop:"org.gnome.Nautilus.desktop"},command:{type:"command",argv:["omarchy","launch","terminal"],detached:true},preset:{type:"preset",preset:"everyday"},page:{type:"page",page:draft.defaultPage}})[type]
  }
  function actionField(key,value) { var a=copy(widget.action); a[key]=value; changeWidget("action",a) }
  function localPath(url) { return decodeURIComponent(String(url).replace(/^file:\/\//,"")) }
  Connections {
    target: root.service
    function onSnapshotChanged() {
      if (!root.draft && root.opened && root.model.presets.length) root.load(root.model.activePreset)
      if (!root.rulesDirty && !root.savingRules) {
        if (JSON.stringify(root.model.rules || []) !== root.rulesBaseline) root.loadRules()
        else root.rulesRevision = root.model.revision || ""
      }
      if (root.opened && root.draft) livePreview.restart()
    }
  }
  onNoticeChanged: if(notice) noticeTimer.restart()
  onTabChanged: if (tab === 1) refreshApps()
  onPreviewContextChanged: { previewGeneration++; boxes = []; if (opened) previewTimer.restart() }
  onOpenedChanged: if (!opened) { previewGeneration++; boxes = [] }
  onModalActiveChanged: if (!modalActive && previousFocus) Qt.callLater(() => { if (root.previousFocus && !root.modalActive) root.previousFocus.forceActiveFocus() })
  Timer { id:noticeTimer; interval:4500; onTriggered:root.notice="" }
  Timer { id: presentTimer; interval: 200; onTriggered:root.call("editor.present",{}) }
  Timer { id: previewTimer; interval: 180; onTriggered: root.preview() }
  Timer { id: livePreview; interval: 400; onTriggered: root.preview() }

  FileDialog {
    id: fileDialog
    title: root.exporting ? "Export preset to a .json file" : "Import preset from a .json file"
    fileMode: root.exporting ? FileDialog.SaveFile : FileDialog.OpenFile
    nameFilters: ["MarchyBar preset (*.json)"]
    defaultSuffix: "json"
    onAccepted: {
      if (root.exporting) root.call("file.export", {id:root.draft.id,path:root.localPath(selectedFile)}, function(ok) {if(ok)root.notice="Preset exported"})
      else root.call("file.import", {path:root.localPath(selectedFile)}, function(ok,p) { if(ok)root.load(p.id) })
    }
  }
  FloatingWindow {
    id: window
    visible: root.opened
    title: "MarchyBar"
    implicitWidth: 1180
    implicitHeight: 800
    minimumSize: Qt.size(960,640)
    color: Color.background
    onClosed: { root.close(); if(root.opened) Qt.callLater(() => { window.visible = true }) }
    Shortcut { sequence: "Ctrl+S"; enabled: root.opened && !root.modalActive && root.tab===0 && root.dirty && !root.saving; onActivated: root.save() }
    Shortcut { sequence: "Ctrl+Z"; enabled: root.opened && !root.modalActive && root.tab===0; onActivated: root.undo() }
    Shortcut { sequence: "Ctrl+Shift+Z"; enabled: root.opened && !root.modalActive && root.tab===0; onActivated: root.redo() }
    Shortcut { sequence: "Escape"; enabled: root.opened && !root.editingSetting; onActivated: { if(root.promptVisible)root.promptVisible=false;else if(root.confirmAction)root.confirmAction=null;else root.close() } }

    Rectangle { anchors.fill: parent; color: Color.background }

    ColumnLayout {
      enabled: !root.modalActive
      anchors.fill: parent; anchors.margins: 24; spacing: 16

      // ── Header ───────────────────────────────────────────────────────────
      RowLayout {
        Layout.fillWidth: true
        spacing: 14
        Rectangle {
          implicitWidth: 44; implicitHeight: 44
          radius: Style.cornerRadius
          color: root.accentSoft
          border.width: 1; border.color: root.accentLine
          Label { anchors.centerIn: parent; text: "▰"; color: Color.accent; font.pixelSize: Style.font.display; font.bold: true }
        }
        ColumnLayout {
          spacing: 1
          Label { text: "MarchyBar"; font.pixelSize: Style.font.display; font.bold: true }
          Hint { text: "Choose what appears on your Touch Bar." }
        }
        Item { Layout.fillWidth: true }
        Rectangle {
          implicitWidth: statusRow.implicitWidth + 26; implicitHeight: statusRow.implicitHeight + 14
          radius: Style.cornerRadius
          color: root.statusFill
          border.width: 1; border.color: root.statusBorder
          RowLayout {
            id: statusRow
            anchors.centerIn: parent
            spacing: 8
            Rectangle { implicitWidth: 8; implicitHeight: 8; radius: 4; color: root.statusColor }
            Label { text: root.statusText; color: root.statusColor; font.bold: true }
          }
        }
        Button { text: "Automatic"; selected: Boolean(root.model.settings.automatic && !root.model.settings.pinnedPreset); tooltipText: root.model.reason || "Follow your app rules"; onClicked: root.call("automatic",{}) }
      }

      // ── Tabs ─────────────────────────────────────────────────────────────
      RowLayout {
        Layout.fillWidth: true
        Rectangle {
          implicitWidth: tabRow.implicitWidth + 10; implicitHeight: tabRow.implicitHeight + 10
          radius: Style.cornerRadius
          color: root.surface
          border.width: 1; border.color: root.hairline
          RowLayout {
            id: tabRow
            anchors.centerIn: parent
            spacing: 4
            Repeater {
              model: ["Presets", "App rules", "Device"]
              Button { required property int index; required property string modelData; text: modelData; selected: root.tab === index; horizontalPadding: 16; onClicked: root.tab = index }
            }
          }
        }
      }

      // ── Alert / notice banner ───────────────────────────────────────────
      Rectangle {
        visible: Boolean(root.alertMessage)
        Layout.fillWidth: true
        implicitHeight: alertRow.implicitHeight + 20
        radius: Style.cornerRadius
        color: root.alertUrgent ? root.urgentSoft : root.accentSoft
        border.width: 1; border.color: root.alertUrgent ? root.urgentLine : root.accentLine
        RowLayout {
          id: alertRow
          anchors.fill: parent
          anchors.leftMargin: 12; anchors.rightMargin: 12; anchors.topMargin: 10; anchors.bottomMargin: 10
          spacing: 10
          Label { text: root.alertUrgent ? "!" : "i"; font.bold: true; color: root.alertUrgent ? Color.urgent : Color.accent }
          Label { id: alert; Layout.fillWidth: true; text: root.alertMessage; color: root.alertUrgent ? Color.urgent : Color.accent }
        }
      }

      StackLayout {
        Layout.fillWidth: true; Layout.fillHeight: true; currentIndex: root.tab

        // ── Presets ────────────────────────────────────────────────────────
        RowLayout {
          spacing: 20
          ColumnLayout {
            Layout.preferredWidth: 224; Layout.maximumWidth: 224; Layout.fillHeight: true; spacing: 8
            Rectangle {
              Layout.fillWidth: true; Layout.fillHeight: true
              color: root.surface; border.width: 1; border.color: root.hairline; radius: Style.cornerRadius
              Controls.ScrollView {
                anchors.fill: parent; anchors.margins: 6
                contentWidth: availableWidth; clip: true
                ColumnLayout {
                  width: parent.width; spacing: 2
                  Repeater { model: root.model.presets || []
                    Button { required property var modelData; Layout.fillWidth: true; text: modelData.name; leftAlign: true; iconText: modelData.customized ? "✎" : ""; selected: root.draft && root.draft.id === modelData.id; tooltipText: modelData.description || ""; onClicked: { var id = modelData.id; root.guard(() => root.load(id)) } }
                  }
                }
              }
            }
            RowLayout {
              Layout.fillWidth: true
              spacing: 6
              Button { objectName: "newPreset"; text: "+ New"; bordered: true; tooltipText: "Create a new preset"; onClicked: root.guard(() => root.prompt("New preset", "My preset", name => root.call("preset.create",{name:name},(ok,p)=>{if(ok)root.load(p.id)}))) }
              Button { text: "Import preset…"; bordered: true; tooltipText: "Load a preset from a .json file"; onClicked: root.guard(() => { root.exporting = false; fileDialog.open() }) }
              Item { Layout.fillWidth: true }
            }
          }
          ColumnLayout {
            Layout.fillWidth: true; Layout.fillHeight: true; spacing: 12; visible: root.draft !== null

            Card {
              Layout.fillWidth: true
              padding: 10
              spacing: 8
              RowLayout {
                spacing: 8
                KeyboardField { Layout.fillWidth: true; text: root.draft ? root.draft.name : ""; objectName: "presetName"; placeholderText: "Preset name"; onKeyboardEdited: root.mutate(d => { d.name = text }) }
                Button { text: "Duplicate"; tooltipText: "Make a copy of this preset"; onClicked: { var from = root.draft.id; var name = root.draft.name; root.guard(() => root.prompt("Duplicate saved preset", name + " copy", value => root.call("preset.create",{name:value,from:from},(ok,p)=>{if(ok)root.load(p.id)}))) } }
                Button { text: "Export preset…"; tooltipText: "Save this preset as a .json file"; onClicked: { root.exporting = true; fileDialog.open() } }
              }
              KeyboardField { Layout.fillWidth: true; text: root.draft ? root.draft.description || "" : ""; placeholderText: "A short description"; onKeyboardEdited: root.mutate(d => { d.description = text }) }
            }

            RowLayout {
              Layout.fillWidth: true; spacing: 8
              Hint { text: "Page" }
              Dropdown { Layout.fillWidth: true; options: root.pageOptions; modelValue: root.page ? root.page.id : ""; onChanged: value => root.selectPage(root.draft.pages.findIndex(p => p.id === value)) }
              Button { text: "+ Add page"; bordered: true; tooltipText: "Add a page to this preset"; onClicked: { if(!root.commitFields())return; root.prompt("New page","New page",name=>{root.mutate(d=>d.pages.push({id:"page-"+Date.now(),name:name,widgets:[{id:"clock",type:"clock",weight:1}]}));root.pageIndex=root.draft.pages.length-1;root.widgetIndex=0}) } }
              Button { text: "Rename page"; tooltipText: "Rename this page"; onClicked: root.prompt("Rename page", root.page.name, name => root.mutate(d => { d.pages[root.pageIndex].name = name })) }
              Button { text: "Remove page"; tooltipText: "Remove this page"; enabled: root.draft && root.draft.pages.length > 1; opacity: enabled ? 1 : 0.4; onClicked: { if(!root.commitFields())return; root.confirm("Remove this page?","Buttons that link to this page must be updated before saving.",()=>{var old=root.page.id;root.mutate(d=>{d.pages.splice(root.pageIndex,1);if(d.defaultPage===old)d.defaultPage=d.pages[0].id;if(d.fnPage===old)d.fnPage=null});root.pageIndex=0;root.widgetIndex=0},"Remove page") } }
            }

            ColumnLayout {
              Layout.fillWidth: true; spacing: 4
              RowLayout {
                Layout.fillWidth: true; spacing: 10
                ColumnLayout {
                  Layout.fillWidth: true; spacing: 4
                  Hint { text: "Default page" }
                  Dropdown { Layout.fillWidth: true; options: root.pageOptions; modelValue: root.draft ? root.draft.defaultPage : ""; onChanged: value => root.mutate(d => { d.defaultPage = value }) }
                }
                ColumnLayout {
                  Layout.fillWidth: true; spacing: 4
                  Hint { text: "When holding Fn" }
                  Dropdown { Layout.fillWidth: true; options: [{value:"",label:"No alternate page"}].concat(root.pageOptions); modelValue: root.draft ? root.draft.fnPage || "" : ""; onChanged: value => root.mutate(d => { d.fnPage = value || null }) }
                }
                ColumnLayout {
                  Layout.fillWidth: true; spacing: 4
                  Hint { text: "Preview size (preview only)" }
                  Dropdown { Layout.fillWidth: true; options: [{value:"2170",label:"2170 · Esc on screen"},{value:"2008",label:"2008 · physical Esc"}]; modelValue: String(root.previewWidth); onChanged: value => { root.previewWidth = Number(value); previewTimer.restart(); root.call("settings.save", {settings:{previewWidth:root.previewWidth}}) } }
                }
              }
              Hint { Layout.fillWidth: true; text: "Pages are screens on the Touch Bar: the default page opens first, and holding Fn shows the alternate page." }
            }

            Rectangle {
              Layout.fillWidth: true
              implicitHeight: previewColumn.implicitHeight + 20
              color: root.surface; border.width: 1; border.color: root.hairline; radius: Style.cornerRadius
              ColumnLayout {
                id: previewColumn
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 10
                spacing: 6
                Rectangle {
                  Layout.fillWidth: true
                  implicitHeight: 56
                  radius: Style.cornerRadius
                  color: Qt.rgba(0, 0, 0, 0.35)
                  border.width: 1; border.color: root.hairline
                  Item {
                    id: previewBox
                    anchors.fill: parent; anchors.margins: 8
                    Image { id: previewImage; anchors.fill: parent; fillMode: Image.PreserveAspectFit; cache: false; source: root.service && root.service.previewPath ? "file://"+root.service.previewPath+"?v="+root.service.frame : "" }
                    Repeater { model: root.boxes
                      Rectangle {
                        id: cell
                        required property var modelData
                        required property int index
                        x: modelData.x/root.previewWidth*previewBox.width
                        width: modelData.w/root.previewWidth*previewBox.width
                        height: previewImage.paintedHeight
                        y: (previewBox.height-height)/2
                        color: "transparent"; border.width: root.widgetIndex === index ? 2 : 0; border.color: Color.accent; radius: Style.cornerRadius
                        MouseArea {
                          anchors.fill: parent; cursorShape: Qt.OpenHandCursor
                          property real startX: 0
                          onPressed: mouse => {
                            var index = cell.index, generation = root.previewGeneration
                            startX = mouse.x
                            if(!root.selectWidget(index) || generation !== root.previewGeneration) mouse.accepted = false
                          }
                          onReleased: mouse => {
                            var position = (cell.x+mouse.x)/previewBox.width*root.previewWidth
                            var target = root.boxes.findIndex(b => position >= b.x && position < b.x+b.w)
                            if(Math.abs(mouse.x-startX) > 10 && target >= 0) root.moveWidget(cell.index, target)
                          }
                        }
                      }
                    }
                  }
                }
                Hint { Layout.fillWidth: true; text: "Preview · Click to select · drag to reorder"; horizontalAlignment: Text.AlignHCenter }
                Label { Layout.fillWidth: true; visible: root.previewError !== ""; text: root.previewError; color: Color.urgent }
              }
            }

            RowLayout {
              Layout.fillHeight: true; Layout.fillWidth: true; spacing: 14
              Rectangle {
                Layout.preferredWidth: 224; Layout.maximumWidth: 224; Layout.fillHeight: true
                color: root.surface; border.width: 1; border.color: root.hairline; radius: Style.cornerRadius
                ColumnLayout {
                  anchors.fill: parent; anchors.margins: 8; spacing: 8
                  Controls.ScrollView {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    contentWidth: availableWidth; clip: true
                    ColumnLayout {
                      width: parent.width; spacing: 2
                      Repeater { model: root.page ? root.page.widgets : []
                        Button { required property var modelData; required property int index; Layout.fillWidth: true; leftAlign: true; iconText: root.widgetGlyph(modelData.type); text: (index+1)+"  "+(modelData.label || modelData.type); selected: root.widgetIndex === index; onClicked: root.selectWidget(index) }
                      }
                    }
                  }
                  RowLayout {
                    spacing: 6
                    Ui.Dropdown { id: addType; objectName: "addWidgetType"; Layout.fillWidth: true; options: (root.model.widgetTypes || []).map(type => ({value:type, label:root.widgetTypeName(type)})); value: "button"; onChanged: value => addType.value = value }
                    Button { text: "Add"; bordered: true; tooltipText: "Add this widget to the page"; onClicked: root.addWidget(addType.value) }
                  }
                }
              }
              Rectangle {
                Layout.fillHeight: true; Layout.fillWidth: true
                color: root.surface; border.width: 1; border.color: root.hairline; radius: Style.cornerRadius
                Controls.ScrollView {
                  anchors.fill: parent; anchors.margins: 14
                  contentWidth: availableWidth; clip: true
                  ColumnLayout {
                    width: parent.width; spacing: 10; visible: Boolean(root.widget !== null)
                    RowLayout {
                      spacing: 6
                      Label { text: root.widget ? root.widgetTypeName(root.widget.type) : ""; font.bold: true; Layout.fillWidth: true }
                      Button { text: "←"; tooltipText: "Move left"; onClicked: root.moveWidget(root.widgetIndex, root.widgetIndex - 1) }
                      Button { text: "→"; tooltipText: "Move right"; onClicked: root.moveWidget(root.widgetIndex, root.widgetIndex + 1) }
                      Button { text: "Remove"; tooltipText: "Remove this widget"; enabled: root.page && root.page.widgets.length > 1; onClicked: { if(!root.commitFields())return; root.mutate(d => d.pages[root.pageIndex].widgets.splice(root.widgetIndex, 1)); root.widgetIndex = Math.max(0, root.widgetIndex - 1) } }
                    }
                    KeyboardField { Layout.fillWidth: true; text: root.widget ? root.widget.label || "" : ""; placeholderText: "Widget label"; onKeyboardEdited: root.changeWidget("label", text) }
                    RowLayout {
                      spacing: 8
                      Hint { text: "Width"; Layout.preferredWidth: 72 }
                      DraftField { Layout.preferredWidth: 70; text: root.widget ? String(root.widget.weight) : "1"; validator: DoubleValidator { bottom: 0.25; top: 12; decimals: 2 } applyValue: value => root.changeWidget("weight", Number.fromLocaleString(Qt.locale(validator.locale), value)) }
                      Hint { text: "Relative width"; Layout.fillWidth: true }
                    }
                    RowLayout {
                      visible: Boolean(root.widget && root.widget.type === "slider"); spacing: 8
                      Hint { text: "Channel"; Layout.preferredWidth: 72 }
                      Dropdown { Layout.fillWidth: true; options: root.model.channels || []; modelValue: root.widget ? root.widget.channel || "volume" : "volume"; onChanged: value => root.changeWidget("channel", value) }
                    }
                    RowLayout {
                      visible: Boolean(root.widget && root.widget.type === "button"); spacing: 8
                      Hint { text: "On tap"; Layout.preferredWidth: 72 }
                      Dropdown { Layout.fillWidth: true; options: ["key","media","workspace","launch","command","preset","page"].map(type => ({value:type, label:root.actionTypeName(type)})); modelValue: root.widget && root.widget.action ? root.widget.action.type : "key"; onChanged: value => { if(root.commitFields()) root.changeWidget("action", root.defaultAction(value)) } }
                    }
                    KeyboardField { Layout.fillWidth: true; visible: Boolean(root.widget && root.widget.type === "button" && root.widget.action && root.widget.action.type === "key"); text: root.widget && root.widget.action ? root.widget.action.key || "" : ""; placeholderText: "Key (Return, F1, s…)"; onKeyboardEdited: root.actionField("key", text) }
                    RowLayout {
                      visible: Boolean(root.widget && root.widget.type === "button" && root.widget.action && root.widget.action.type === "key")
                      spacing: 6
                      Item { Layout.preferredWidth: 72 }
                      Repeater { model: ["ctrl","alt","shift","logo"]
                        Button { required property string modelData; text: modelData === "logo" ? "Super" : modelData; selected: Boolean(root.widget && root.widget.action && (root.widget.action.modifiers || []).includes(modelData)); onClicked: { var m = (root.widget.action.modifiers || []).slice(); var i = m.indexOf(modelData); if(i < 0) m.push(modelData); else m.splice(i, 1); root.actionField("modifiers", m) } }
                      }
                    }
                    Dropdown { Layout.fillWidth: true; visible: Boolean(root.widget && root.widget.type === "button" && root.widget.action && root.widget.action.type === "media"); options: ["play-pause","previous","next","stop"]; modelValue: root.widget && root.widget.action ? root.widget.action.command || "play-pause" : "play-pause"; onChanged: value => root.actionField("command", value) }
                    DraftField { Layout.fillWidth: true; visible: Boolean(root.widget && root.widget.type === "button" && root.widget.action && root.widget.action.type === "workspace"); text: root.widget && root.widget.action ? String(root.widget.action.workspace || 1) : "1"; validator: IntValidator { bottom: 1; top: 99 } applyValue: value => root.actionField("workspace", Number.fromLocaleString(Qt.locale(validator.locale), value)) }
                    KeyboardField { Layout.fillWidth: true; visible: Boolean(root.widget && root.widget.type === "button" && root.widget.action && root.widget.action.type === "launch"); text: root.widget && root.widget.action ? root.widget.action.desktop || "" : ""; placeholderText: "Application desktop ID"; onKeyboardEdited: root.actionField("desktop", text) }
                    DraftField { Layout.fillWidth: true; visible: Boolean(root.widget && root.widget.type === "button" && root.widget.action && root.widget.action.type === "command"); text: root.widget && root.widget.action ? JSON.stringify(root.widget.action.argv || []) : "[]"; placeholderText: '["program", "argument"]'; applyValue: value => { var argv = JSON.parse(value); if(!Array.isArray(argv) || !argv.length || argv.some(a => typeof a !== "string")) throw new Error("Use a JSON array of command arguments"); root.actionField("argv", argv) } }
                    Button { visible: Boolean(root.widget && root.widget.type === "button" && root.widget.action && root.widget.action.type === "command"); text: "Run independently"; selected: Boolean(root.widget && root.widget.action && root.widget.action.detached); tooltipText: "For applications that stay open. Do not wait for exit or capture output."; onClicked: root.actionField("detached", !root.widget.action.detached) }
                    Dropdown { Layout.fillWidth: true; visible: Boolean(root.widget && root.widget.type === "button" && root.widget.action && root.widget.action.type === "preset"); options: root.presetOptions; modelValue: root.widget && root.widget.action ? root.widget.action.preset || "everyday" : "everyday"; onChanged: value => root.actionField("preset", value) }
                    Dropdown { Layout.fillWidth: true; visible: Boolean(root.widget && root.widget.type === "button" && root.widget.action && root.widget.action.type === "page"); options: root.pageOptions; modelValue: root.widget && root.widget.action ? root.widget.action.page || "" : ""; onChanged: value => root.actionField("page", value) }
                    RowLayout {
                      visible: Boolean(root.widget && root.widget.type === "button"); spacing: 8
                      Hint { text: "Hold action"; Layout.preferredWidth: 72 }
                      DraftField { Layout.fillWidth: true; text: root.widget && root.widget.holdAction ? JSON.stringify(root.widget.holdAction) : ""; placeholderText: '{"type":"media","command":"play-pause"}'; applyValue: value => { var action = value.trim() ? JSON.parse(value) : null; if(action !== null && (typeof action !== "object" || Array.isArray(action) || !action.type)) throw new Error("Hold action must be an action object"); root.mutate(d => { if(action) d.pages[root.pageIndex].widgets[root.widgetIndex].holdAction = action; else delete d.pages[root.pageIndex].widgets[root.widgetIndex].holdAction }) } }
                    }
                  }
                }
              }
            }

            Rectangle {
              Layout.fillWidth: true
              implicitHeight: actionRow.implicitHeight + 14
              color: root.surface; border.width: 1; border.color: root.hairline; radius: Style.cornerRadius
              RowLayout {
                id: actionRow
                anchors.fill: parent
                anchors.leftMargin: 8; anchors.rightMargin: 8; anchors.topMargin: 7; anchors.bottomMargin: 7
                spacing: 6
                Button { text: "Reload"; tooltipText: "Discard unsaved changes and reload the saved preset"; onClicked: { var id = root.draft.id; root.guard(() => root.load(id)) } }
                Button { text: "Undo"; enabled: root.history.length > 0; onClicked: root.undo() }
                Button { text: "Redo"; enabled: root.future.length > 0; onClicked: root.redo() }
                Button { text: root.draftBundled ? "Restore original" : "Delete preset"; tooltipText: root.draftBundled ? "Discard your edits and restore the bundled preset" : "Delete this custom preset"; onClicked: { var p = root.model.presets.find(p => p.id === root.draft.id); var revision = root.editRevision; root.confirm(p.bundled ? "Restore original preset?" : "Delete this preset?", p.bundled ? "Your edits to this preset will be removed." : "App rules and the default will use Everyday instead.", () => root.call(p.bundled ? "preset.restore" : "preset.delete", {id:p.id,replacement:"everyday"}, ok => { if(ok) root.load(p.bundled ? p.id : "everyday") }, revision), p.bundled ? "Restore original" : "Delete preset") } }
                Item { Layout.fillWidth: true }
                Hint { text: root.dirty ? "Unsaved changes" : "Saved"; color: root.dirty ? Color.accent : Color.muted; font.bold: root.dirty }
                Button { text: root.model.trialEnds ? "Stop trial" : "Try on Touch Bar"; tooltipText: root.model.trialEnds ? "Stop the trial and go back to the previous layout" : "Show this draft on the Touch Bar for 20 seconds, then roll back"; onClicked: root.call(root.model.trialEnds ? "revert" : "try", root.model.trialEnds ? {} : {preset:root.draft,page:root.page.id}) }
                Button { objectName: "savePreset"; text: "Save"; bordered: true; selected: root.dirty; enabled: root.dirty && !root.saving; tooltipText: "Save changes (Ctrl+S)"; onClicked: root.save() }
                Button { text: "Always use"; bordered: true; selected: Boolean(root.draft && root.model.settings.pinnedPreset === root.draft.id); enabled: !root.dirty; tooltipText: root.dirty ? "Save your changes first" : "Always use this preset instead of automatic app switching"; onClicked: root.call("preset.apply",{id:root.draft.id}) }
              }
            }
          }
        }

        // ── App rules ──────────────────────────────────────────────────────
        ColumnLayout {
          spacing: 12
          Label { text: "A layout for every app"; font.bold: true; font.pixelSize: Style.font.heading }
          Hint { text: "Pick a layout for each app. The first matching rule wins, so order matters."; Layout.fillWidth: true }
          Controls.ScrollView {
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true
            contentWidth: availableWidth
            ColumnLayout {
              width: parent.width; spacing: 10
              Rectangle {
                visible: root.ruleDraft.length === 0
                Layout.fillWidth: true
                implicitHeight: emptyRules.implicitHeight + 36
                color: root.surface; border.width: 1; border.color: root.hairline; radius: Style.cornerRadius
                ColumnLayout {
                  id: emptyRules
                  anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 18
                  spacing: 4
                  Label { text: "No app rules yet"; font.bold: true; Layout.alignment: Qt.AlignHCenter }
                  Hint { text: "Add a rule to choose a Touch Bar layout for specific apps."; Layout.alignment: Qt.AlignHCenter }
                }
              }
              Repeater { model: root.ruleDraft
                Rectangle {
                  id: ruleRow
                  required property var modelData
                  required property int index
                  Layout.fillWidth: true
                  implicitHeight: ruleColumn.implicitHeight + 24
                  opacity: ruleRow.modelData.enabled ? 1 : 0.6
                  color: root.surface; border.width: 1; border.color: root.hairline; radius: Style.cornerRadius
                  ColumnLayout {
                    id: ruleColumn
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 12
                    spacing: 10
                    RowLayout {
                      spacing: 8
                      Rectangle {
                        implicitWidth: 24; implicitHeight: 24; radius: Style.cornerRadius
                        color: root.accentSoft
                        Label { anchors.centerIn: parent; text: String(ruleRow.index + 1); color: Color.accent; font.bold: true; font.pixelSize: Style.font.bodySmall }
                      }
                      Ui.ToggleSwitch { checked: ruleRow.modelData.enabled; onToggled: root.editRule(ruleRow.index, "enabled", !checked) }
                      KeyboardField { Layout.fillWidth: true; text: ruleRow.modelData.name; placeholderText: "Rule name"; onKeyboardEdited: root.editRuleText(ruleRow.modelData.id, "name", text) }
                      Hint { text: "Preset" }
                      Dropdown { Layout.preferredWidth: 180; options: root.presetOptions; modelValue: ruleRow.modelData.preset; onChanged: value => root.editRule(ruleRow.index, "preset", value) }
                      Button { text: "↑"; tooltipText: "Move up"; enabled: ruleRow.index > 0; onClicked: root.moveRule(ruleRow.index, -1) }
                      Button { text: "↓"; tooltipText: "Move down"; enabled: ruleRow.index < root.ruleDraft.length - 1; onClicked: root.moveRule(ruleRow.index, 1) }
                      Button { text: "Remove"; tooltipText: "Remove this rule"; onClicked: { var r = root.copy(root.editedRules); r.splice(ruleRow.index, 1); root.ruleTextEdits = ({}); root.ruleDraft = r } }
                    }
                    RowLayout {
                      spacing: 8
                      Hint { text: "App"; Layout.preferredWidth: 34 }
                      Dropdown {
                        Layout.fillWidth: true
                        options: root.appOptions(ruleRow.modelData.app)
                        modelValue: ruleRow.modelData.app
                        onChanged: value => {
                          if (value === root.customAppPattern) root.prompt("App pattern (for example *firefox*)", ruleRow.modelData.app, name => root.editRule(ruleRow.index, "app", name.trim()))
                          else root.editRule(ruleRow.index, "app", value)
                        }
                      }
                      Hint { text: "Window title"; Layout.preferredWidth: 84 }
                      KeyboardField { Layout.fillWidth: true; text: ruleRow.modelData.title; placeholderText: "Window title contains (optional)"; onKeyboardEdited: root.editRuleText(ruleRow.modelData.id, "title", text) }
                    }
                  }
                }
              }
            }
          }
          RowLayout {
            spacing: 8
            Button { text: "+ Add rule"; bordered: true; onClicked: { var r = root.copy(root.editedRules); r.push({id:"rule-"+Date.now(),name:"New rule",enabled:true,app:"*",title:"",preset:"everyday"}); root.ruleTextEdits = ({}); root.ruleDraft = r } }
            Item { Layout.fillWidth: true }
            Button { text: "Discard"; enabled: root.rulesDirty; onClicked: root.loadRules() }
            Button { text: "Save rules"; bordered: true; selected: root.rulesDirty; enabled: root.rulesDirty && !root.savingRules; onClicked: root.saveRules() }
          }
        }

        // ── Device ─────────────────────────────────────────────────────────
        Controls.ScrollView {
          contentWidth: availableWidth
          clip: true
          ColumnLayout {
            width: parent.width; spacing: 14

            Card {
              Layout.fillWidth: true
              padding: 14
              spacing: 12
              RowLayout {
                spacing: 10
                Label { text: "Touch Bar"; font.bold: true; font.pixelSize: Style.font.heading }
                Item { Layout.fillWidth: true }
                Hint { text: (root.modelName(root.model.hardware.model) || "Detecting hardware") + (root.model.hardware.kernel ? " · " + root.model.hardware.kernel : "") }
              }
              Label { visible: Boolean(root.model.hardware.kernelNote); text: root.model.hardware.kernelNote || ""; color: Color.urgent; wrapMode: Text.Wrap; Layout.fillWidth: true }
              RowLayout {
                spacing: 8
                Button { text: "Set up Touch Bar"; bordered: true; enabled: Boolean(root.service); tooltipText: "Install or update the device helper"; onClicked: root.service.setupSystem() }
                Button {
                  text: root.model.status === "ready" ? "Disable Touch Bar" : "Enable Touch Bar"; bordered: true; enabled: Boolean(root.model.hardware.broker)
                  tooltipText: root.model.status === "ready" ? "Restore the previous Touch Bar controls" : "Enable the Touch Bar"
                  onClicked: {
                    if (root.model.status === "ready") root.confirm("Turn off the Touch Bar?", "MarchyBar will stop and the built-in Touch Bar controls will return. You can turn it on again later.", () => root.call("hardware.disable", {}), "Turn off")
                    else root.call("hardware.enable", {})
                  }
                }
                Button { text: "Refresh diagnostics"; tooltipText: "Show detected hardware, kernel and backend details"; onClicked: root.call("diagnostics", {}, (ok, d) => { if(ok) diagnostic.text = JSON.stringify(d, null, 2) }) }
              }
            }

            Card {
              Layout.fillWidth: true
              padding: 14
              spacing: 10
              Label { text: "Preferences"; font.bold: true; font.pixelSize: Style.font.heading }
              RowLayout {
                spacing: 10
                Hint { text: "Default preset"; Layout.preferredWidth: 240 }
                Dropdown {
                  id: defaultPreset; Layout.preferredWidth: 260; options: root.presetOptions; modelValue: root.model.settings.defaultPreset || "everyday"
                  property bool pending: false
                  enabled: !pending
                  onChanged: value => { pending = true; root.call("settings.save", {settings:{defaultPreset:value}}, () => { defaultPreset.pending = false; defaultPreset.syncValue() }) }
                }
              }
              RowLayout { spacing: 10; Hint { text: "Touch Bar brightness (0–100%)"; Layout.preferredWidth: 300 } SettingNumber { id: brightnessField; Layout.preferredWidth: 120; savedValue: Math.round((root.model.settings.brightness ?? 128) / 255 * 100); minimum: 0; maximum: 100; onCommitted: (value, complete) => root.call("settings.save", {settings:{brightness:Math.round(value / 100 * 255)}}, complete) } }
              RowLayout { spacing: 10; Hint { text: "Dim after seconds (0 = never)"; Layout.preferredWidth: 300 } SettingNumber { id: dimAfterField; objectName: "dimAfter"; Layout.preferredWidth: 120; savedValue: root.model.settings.dimAfter ?? 0; maximum: 3600; onCommitted: (value, complete) => root.call("settings.save", {settings:{dimAfter:value}}, complete) } }
              RowLayout { spacing: 10; Hint { text: "Turn off after seconds (0 = never)"; Layout.preferredWidth: 300 } SettingNumber { id: offAfterField; objectName: "offAfter"; Layout.preferredWidth: 120; savedValue: root.model.settings.offAfter ?? 0; maximum: 7200; onCommitted: (value, complete) => root.call("settings.save", {settings:{offAfter:value}}, complete) } }
            }

            Card {
              visible: diagnostic.text !== ""
              Layout.fillWidth: true
              padding: 14
              spacing: 8
              Label { text: "Diagnostics"; font.bold: true; font.pixelSize: Style.font.heading }
              Label { id: diagnostic; Layout.fillWidth: true; text: ""; font.pixelSize: Style.font.bodySmall; color: Color.muted; wrapMode: Text.Wrap }
            }

            Card {
              Layout.fillWidth: true
              padding: 14
              spacing: 10
              Label { text: "Updates"; font.bold: true; font.pixelSize: Style.font.heading }
              Hint { text: "Opens a Terminal window to update MarchyBar. Your presets are kept."; Layout.fillWidth: true }
              RowLayout {
                spacing: 8
                Button { text: "Update MarchyBar"; bordered: true; enabled: Boolean(root.service); onClicked: root.updateSystem(false) }
              }
            }
          }
        }
      }
    }

    Controls.Popup {
      anchors.centerIn: parent; width: parent.width; height: parent.height; visible: root.modalActive
      modal: true; focus: true; padding: 0; closePolicy: Controls.Popup.NoAutoClose
      background: Rectangle { color: Qt.rgba(0, 0, 0, 0.6) }
      onOpened: { if(root.promptVisible) promptField.forceActiveFocus(); else cancelButton.forceActiveFocus() }
      Rectangle {
        anchors.centerIn: parent; width: 520; height: dialogContent.implicitHeight + 56; color: Color.background; border.color: Color.accent; border.width: 1; radius: Style.cornerRadius
        Keys.onEscapePressed: { root.confirmAction = null; root.promptVisible = false }
        ColumnLayout {
          id: dialogContent; anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 28; spacing: 16
          Rectangle {
            implicitWidth: 32; implicitHeight: 4; radius: 2; color: Color.accent
            Layout.alignment: Qt.AlignLeft
          }
          Label { text: root.promptVisible ? root.promptTitle : root.confirmTitle; font.bold: true; font.pixelSize: Style.font.title; Layout.fillWidth: true }
          Label { visible: !root.promptVisible; text: root.confirmText; Layout.fillWidth: true; color: Color.muted }
          KeyboardField { id: promptField; objectName: "promptField"; visible: root.promptVisible; Layout.fillWidth: true; text: root.promptValue; onKeyboardEdited: root.promptValue = text; onAccepted: if(root.promptValue.trim()){var action=root.promptAction;root.promptVisible=false;action(root.promptValue.trim())} }
          RowLayout {
            spacing: 8
            Item { Layout.fillWidth: true }
            Button { id: cancelButton; text: "Cancel"; bordered: true; onClicked: { root.confirmAction = null; root.promptVisible = false } }
            Button { text: root.promptVisible ? "Create" : root.confirmLabel; bordered: true; selected: true; onClicked: { if(root.promptVisible) { if(!root.promptValue.trim()) return; var action = root.promptAction; root.promptVisible = false; action(root.promptValue.trim()) } else { var action = root.confirmAction; root.confirmAction = null; action() } } }
          }
        }
      }
    }
  }
}
