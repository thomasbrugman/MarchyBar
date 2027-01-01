pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "editor"
import "editor/Catalog.js" as Catalog

// The editor window and everything it knows. The pages in editor/ only show this
// state and call these functions.
Item {
  id: root
  property var shell: null
  property var manifest: null
  property string omarchyPath: ""
  property var pluginRegistry: null
  property var barWidgetRegistry: null
  property var service: shell ? shell.serviceFor("io.github.thomasbrugman.marchybar") : null
  readonly property var model: service ? service.snapshot : ({ presets: [], rules: [], settings: {}, data: {}, hardware: {} })
  readonly property string status: service && service.status || model.status || "starting"
  readonly property string version: manifest && manifest.version || model.version || ""
  property bool opened: false
  readonly property var tabs: [{ id: "layouts", label: "Layouts", icon: Catalog.icons.layouts }, { id: "apps", label: "Apps", icon: Catalog.icons.apps }, { id: "device", label: "Touch Bar", icon: Catalog.icons.touchbar }]
  property int tab: 0
  // The scene, for tests/qml.
  readonly property Item view: window.contentItem

  // ── Draft layout ─────────────────────────────────────────────────────────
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
  property bool gestureActive: false
  property var gestureStart: null
  property bool recordingKeys: false
  readonly property bool dirty: Boolean(draft && (pendingFields.length > 0 || JSON.stringify(draft) !== savedDraft))
  readonly property var page: draft && draft.pages[pageIndex] ? draft.pages[pageIndex] : null
  readonly property var widget: page && page.widgets[widgetIndex] ? page.widgets[widgetIndex] : null
  readonly property var saved: draft ? (model.presets || []).find(p => p.id === draft.id) || null : null
  readonly property bool draftBundled: Boolean(saved && saved.bundled)
  readonly property bool draftCustomized: Boolean(saved && saved.customized)
  readonly property var presetOptions: (model.presets || []).map(p => ({ value: p.id, label: p.name }))
  readonly property var pageOptions: draft ? draft.pages.map(p => ({ value: p.id, label: p.name })) : []

  // ── App rules ────────────────────────────────────────────────────────────
  property var ruleDraft: []
  property string rulesBaseline: "[]"
  property string rulesRevision: ""
  property int rulesGeneration: 0
  property bool savingRules: false
  property var ruleTextEdits: ({})
  readonly property var editedRules: ruleDraft.map(r => Object.assign({}, r, ruleTextEdits[r.id] || {}))
  readonly property bool rulesDirty: JSON.stringify(editedRules) !== rulesBaseline
  property var appCatalog: []
  readonly property string customAppPattern: "__custom__"

  // ── Device ───────────────────────────────────────────────────────────────
  readonly property bool deviceReady: status === "ready"
  // The real panel when there is one, else the one this Mac model has.
  readonly property int previewWidth: deviceReady && model.geometry ? model.geometry.width
    : Catalog.panelWidth((model.hardware || {}).model) || ((model.settings || {}).previewWidth === 2008 ? 2008 : 2170)
  readonly property bool needsAttention: ["setup-required", "wrong-kernel", "error"].includes(status)
  readonly property color statusColor: needsAttention ? Commons.Color.urgent : deviceReady ? Commons.Color.accent : Util.alpha(Commons.Color.foreground, 0.5)

  // ── Messages ─────────────────────────────────────────────────────────────
  property string notice: ""
  property bool noticeUrgent: false
  property var confirmAction: null
  property string confirmTitle: ""
  property string confirmText: ""
  property string confirmLabel: "Confirm"
  property bool promptVisible: false
  property string promptTitle: ""
  property string promptValue: ""
  property string promptLabel: "Create"
  property var promptAction: null
  property bool exporting: false
  readonly property bool modalActive: Boolean(confirmAction) || promptVisible
  property var previousFocus: null
  readonly property string problem: (service && service.error) || model.error || ""
  property string dismissedProblem: ""

  function copy(v) { return JSON.parse(JSON.stringify(v)) }
  function call(method, params, callback, revision) { if (service) service.request(method, params, callback, revision) }
  function notify(text, urgent) { notice = text; noticeUrgent = Boolean(urgent); noticeTimer.restart() }
  function presetName(id) { var p = (model.presets || []).find(p => p.id === id); return p ? p.name : id || "" }

  // ── Window ───────────────────────────────────────────────────────────────
  function open(payload) {
    var wanted = -1
    try { wanted = tabs.findIndex(t => t.id === JSON.parse(payload || "{}").page) } catch (e) {}
    if (wanted >= 0) tab = wanted
    else if (!opened && status === "setup-required") tab = 2
    opened = true; window.visible = true; presentTimer.restart()
    if (service) { service.editorOpen = true; service.heartbeat() }
    if (!draft && model.presets.length) load(model.activePreset || model.presets[0].id)
    if (!rulesDirty) loadRules()
    previewTimer.restart()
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
    if (dirty || rulesDirty) confirm("Discard your changes?", "You have changes that are not saved.", function() { root.clearFields(); root.draftGeneration++; root.draft = null; root.savedDraft = ""; root.loadRules(); action() }, "Discard")
    else action()
  }
  function rememberFocus() { if (!modalActive) { var w = window.contentItem.Window.window; previousFocus = w ? w.activeFocusItem : null } }
  function confirm(title, text, action, acceptText) { rememberFocus(); confirmTitle = title; confirmText = text; confirmAction = action; confirmLabel = acceptText || "Confirm" }
  function prompt(title, value, action, acceptText) { rememberFocus(); promptTitle = title; promptValue = value; promptAction = action; promptLabel = acceptText || "Create"; promptVisible = true; Qt.callLater(() => { promptField.forceActiveFocus(); promptField.selectAll() }) }
  function dismissModal() { confirmAction = null; promptVisible = false }
  function acceptModal() {
    var action
    if (promptVisible) { if (!promptValue.trim()) return; action = promptAction; var value = promptValue.trim(); promptVisible = false; action(value) }
    else { action = confirmAction; confirmAction = null; action() }
  }
  function goBack() { if (modalActive) dismissModal(); else close() }
  function saveCurrent() { if (tab === 0) save(); else if (tab === 1) saveRules() }

  // ── Editing ──────────────────────────────────────────────────────────────
  function clearFields() { for (var field of pendingFields.slice()) field.clearEdit() }
  function commitFields() {
    for (var field of pendingFields.slice()) if (!field.commitEdit()) return false
    return true
  }
  function load(id) {
    var p = model.presets.find(p => p.id === id)
    if (!p) return
    clearFields(); draftGeneration++; gestureActive = false
    var next = copy(p); delete next.bundled; delete next.customized
    pageIndex = 0; widgetIndex = 0; history = []; future = []
    draft = next; savedDraft = JSON.stringify(next); editRevision = model.revision || ""
  }
  function reload() { clearFields(); load(draft.id) }
  function mutate(fn) {
    if (!draft) return
    var d = copy(draft)
    fn(d)
    history = history.slice(-49).concat([copy(draft)]); future = []; draft = d
  }
  function step(from, to) {
    if (!commitFields() || !from.length) return null
    var next = from[from.length - 1]
    pageIndex = Math.min(pageIndex, next.pages.length - 1)
    widgetIndex = Math.min(widgetIndex, next.pages[pageIndex].widgets.length - 1)
    return next
  }
  function undo() { if (!commitFields()) return; var next = step(history); if (!next) return; future = future.concat([copy(draft)]); history = history.slice(0, -1); draft = next }
  function redo() { if (!commitFields()) return; var next = step(future); if (!next) return; history = history.concat([copy(draft)]); future = future.slice(0, -1); draft = next }
  // A drag changes the draft many times and is one step to undo.
  function beginGesture() { if (!draft || !commitFields()) return false; gestureActive = true; gestureStart = copy(draft); return true }
  function gestureWidget(key, value) {
    if (!gestureActive || !widget || widget[key] === value) return
    var d = copy(draft); d.pages[pageIndex].widgets[widgetIndex][key] = value; draft = d
  }
  function endGesture() {
    if (!gestureActive) return
    gestureActive = false
    if (JSON.stringify(gestureStart) !== JSON.stringify(draft)) { history = history.slice(-49).concat([gestureStart]); future = [] }
    gestureStart = null
  }

  function selectWidget(index) { if (!commitFields()) return false; widgetIndex = index; return true }
  function selectPage(index) { if (index < 0 || !commitFields()) return false; widgetIndex = 0; pageIndex = index; return true }
  function changeWidget(key, value) {
    if (!widget || JSON.stringify(widget[key]) === JSON.stringify(value)) return
    mutate(d => { var w = d.pages[pageIndex].widgets[widgetIndex]; if (value === undefined) delete w[key]; else w[key] = value })
  }
  function setChannel(channel) { if (widget && widget.channel !== channel && commitFields()) mutate(d => { var w = d.pages[pageIndex].widgets[widgetIndex]; w.channel = channel; w.label = Catalog.channels[channel].name }) }
  function moveWidget(from, to) {
    if (!page || !Number.isInteger(from) || !Number.isInteger(to) || from < 0 || from >= page.widgets.length || to < 0 || to >= page.widgets.length || from === to) return
    if (!commitFields()) return
    mutate(d => { var list = d.pages[pageIndex].widgets; list.splice(to, 0, list.splice(from, 1)[0]) }); widgetIndex = to
  }
  function insertWidget(w) {
    if (page.widgets.length >= 24) { notify("A page holds up to 24 widgets", true); return }
    // The id tells widgets apart; two can be added within a millisecond.
    var id = "widget-" + Date.now(), n = 1
    while (page.widgets.some(o => o.id === id)) id = "widget-" + Date.now() + "-" + n++
    w.id = id
    if (Catalog.layout(page.widgets.concat([w]), previewWidth).missing > 0) { notify("There is no room for that here. Remove a widget or add a page.", true); return }
    var at = widgetIndex + 1
    mutate(d => d.pages[pageIndex].widgets.splice(at, 0, w)); widgetIndex = at
  }
  function addWidget(type) {
    if (!page || !commitFields()) return
    var w = { id: "", type: type, label: Catalog.widgets[type] ? Catalog.widgets[type].name : type, weight: ["slider", "media", "workspaces"].includes(type) ? 2 : 1 }
    if (type === "button") w.action = defaultAction("key")
    if (type === "slider") { w.channel = "volume"; w.label = "Volume" }
    insertWidget(w)
  }
  function duplicateWidget() { if (widget && commitFields()) insertWidget(copy(widget)) }
  function removeWidget() {
    if (!page || page.widgets.length < 2) return
    clearFields()
    var at = widgetIndex
    widgetIndex = Math.max(0, at - 1)
    mutate(d => d.pages[pageIndex].widgets.splice(at, 1))
  }
  function defaultAction(type) {
    var app = appCatalog.find(a => /firefox|chrom|nautilus|files/i.test(a.id)) || appCatalog[0]
    return ({
      key: { type: "key", key: "Return", modifiers: [] }, media: { type: "media", command: "play-pause" }, workspace: { type: "workspace", workspace: 1 },
      launch: { type: "launch", desktop: app ? app.id + ".desktop" : "org.gnome.Nautilus.desktop" },
      command: { type: "command", argv: ["omarchy", "launch", "terminal"], detached: true },
      preset: { type: "preset", preset: "everyday" }, page: { type: "page", page: draft.defaultPage }
    })[type]
  }

  // ── Pages ────────────────────────────────────────────────────────────────
  function addPage() {
    if (!commitFields()) return
    prompt("Name the new page", "More", name => {
      root.mutate(d => d.pages.push({ id: "page-" + Date.now(), name: name.slice(0, 60), widgets: [{ id: "clock", type: "clock", label: "Clock", weight: 1 }] }))
      root.widgetIndex = 0; root.pageIndex = root.draft.pages.length - 1
    })
  }
  function renamePage() { prompt("Rename page", page.name, name => root.mutate(d => { d.pages[root.pageIndex].name = name.slice(0, 60) }), "Rename") }
  function setFirstPage() { mutate(d => { d.defaultPage = d.pages[pageIndex].id }) }
  function toggleFnPage() { mutate(d => { var id = d.pages[pageIndex].id; d.fnPage = d.fnPage === id ? null : id }) }
  function removePage() {
    if (!commitFields()) return
    var id = page.id, links = draft.pages.some(p => p.id !== id && p.widgets.some(w => [w.action, w.holdAction].some(a => a && a.type === "page" && a.page === id)))
    confirm("Remove the page " + page.name + "?", links ? "Buttons that open this page will open the first page instead." : "You can undo this until you save.", () => {
      var at = root.pageIndex
      root.widgetIndex = 0; root.pageIndex = 0
      root.mutate(d => {
        d.pages.splice(at, 1)
        if (d.defaultPage === id) d.defaultPage = d.pages[0].id
        if (d.fnPage === id) d.fnPage = null
        for (var p of d.pages) for (var w of p.widgets) for (var a of [w.action, w.holdAction]) if (a && a.type === "page" && a.page === id) a.page = d.defaultPage
      })
    }, "Remove")
  }

  // ── Layouts ──────────────────────────────────────────────────────────────
  function save() {
    if (modalActive || saving || !draft || !commitFields() || !dirty) return
    var submitted = copy(draft), generation = draftGeneration
    saving = true
    call("preset.save", { preset: submitted }, function(ok, data) {
      root.saving = false
      if (ok && generation === root.draftGeneration) { root.savedDraft = JSON.stringify(submitted); root.editRevision = root.model.revision; root.notify("Saved") }
    }, editRevision)
  }
  function createLayout() { guard(() => root.prompt("Name the new layout", "My layout", name => root.call("preset.create", { name: name.slice(0, 80) }, (ok, p) => { if (ok) root.load(p.id) }))) }
  function duplicateLayout() {
    var from = draft.id, name = draft.name
    guard(() => root.prompt("Name the copy", name + " copy", value => root.call("preset.create", { name: value.slice(0, 80), from: from }, (ok, p) => { if (ok) root.load(p.id) })))
  }
  function importLayout() { guard(() => { root.exporting = false; fileDialog.open() }) }
  function exportLayout() { if (dirty) { notify("Save your changes first, then export", true); return } exporting = true; fileDialog.open() }
  function resetLayout() {
    var id = draft.id, bundled = draftBundled, revision = editRevision
    confirm(bundled ? "Restore the original " + presetName(id) + "?" : "Delete " + presetName(id) + "?",
      bundled ? "Your edits to this layout will be removed." : "Apps that use it will show Everyday instead.",
      () => root.call(bundled ? "preset.restore" : "preset.delete", { id: id, replacement: "everyday" }, ok => { if (ok) { root.clearFields(); root.load(bundled ? id : "everyday") } }, revision),
      bundled ? "Restore" : "Delete")
  }
  function useLayout(id) { call("preset.apply", { id: id }, ok => { if (ok) root.notify(root.presetName(id) + " now shows in every app") }) }
  function setFollowing(on) { if (on) call("automatic", {}); else if (model.activePreset) useLayout(model.activePreset) }
  function toggleTrial() {
    if (model.trialEnds) { call("revert", {}); return }
    if (commitFields()) call("try", { preset: draft, page: page.id }, ok => { if (ok) root.notify("On your Touch Bar for 20 seconds") })
  }
  function preview() { if (opened && draft && page) call("preview", { preset: draft, page: page.id, width: previewWidth }) }

  // ── App rules ────────────────────────────────────────────────────────────
  function loadRules() { rulesGeneration++; ruleTextEdits = ({}); ruleDraft = copy(model.rules || []); rulesBaseline = JSON.stringify(ruleDraft); rulesRevision = model.revision || "" }
  function setRules(next) { ruleTextEdits = ({}); ruleDraft = next }
  function editRuleText(id, key, value) { var edits = copy(ruleTextEdits); if (!edits[id]) edits[id] = {}; edits[id][key] = value; ruleTextEdits = edits }
  function editRule(index, key, value) { var r = copy(editedRules); r[index][key] = value; setRules(r) }
  function moveRule(index, delta) { var r = copy(editedRules), to = index + delta; if (to < 0 || to >= r.length) return; r.splice(to, 0, r.splice(index, 1)[0]); setRules(r) }
  function removeRule(index) { var r = copy(editedRules); r.splice(index, 1); setRules(r) }
  function addRule() { setRules(copy(editedRules).concat([{ id: "rule-" + Date.now(), name: "Any app", enabled: true, app: "*", title: "", preset: model.settings.defaultPreset || "everyday" }])) }
  function setRuleApp(index, value) {
    if (value === customAppPattern) { prompt("Match app names, for example *firefox*", editedRules[index].app, pattern => root.setRuleApp(index, pattern), "Use"); return }
    var r = copy(editedRules); r[index].app = value
    var app = appCatalog.find(a => a.pattern === value)
    r[index].name = (app ? app.name : Catalog.appLabel({ app: value }, [])).slice(0, 80)
    // Below a row that already matches this app, the new choice would do nothing.
    var above = Catalog.coveredBy(r, index)
    if (above >= 0) { r.splice(above, 0, r.splice(index, 1)[0]); notify("Moved above " + r[above + 1].name + ", so that it works") }
    setRules(r)
  }
  function saveRules() {
    if (savingRules || modalActive) return
    var submitted = copy(editedRules), generation = rulesGeneration
    savingRules = true
    call("rules.save", { rules: submitted }, function(ok) {
      root.savingRules = false
      if (ok && generation === root.rulesGeneration) { root.rulesBaseline = JSON.stringify(submitted); root.rulesRevision = root.model.revision; root.notify("Saved") }
    }, rulesRevision)
  }
  function refreshApps() { call("apps.list", {}, function(ok, data) { if (ok && data && Array.isArray(data.apps)) root.appCatalog = data.apps }) }
  function appOptions(rule) {
    var list = appCatalog.map(a => ({ value: a.pattern, label: a.name || a.pattern, detail: a.running ? "open" : "" }))
    if (rule.app && rule.app !== "*" && !list.some(o => o.value === rule.app)) list.unshift({ value: rule.app, label: Catalog.appLabel(rule, appCatalog), detail: "custom" })
    return list.concat([{ value: "*", label: "Any app" }, { value: customAppPattern, label: "Custom pattern…" }])
  }
  function launchOptions(desktop) {
    var list = appCatalog.map(a => ({ value: a.id + ".desktop", label: a.name || a.id }))
    if (desktop && !list.some(o => o.value === desktop)) list.unshift({ value: desktop, label: desktop.replace(/\.desktop$/, "") })
    return list
  }

  // ── Device ───────────────────────────────────────────────────────────────
  function setDevice(on) { call(on ? "hardware.enable" : "hardware.disable", {}) }
  function refreshHardware() { call("hardware.refresh", {}) }
  function updateSystem(withOmarchy) {
    guard(function() {
      root.confirm("Update " + (withOmarchy ? "MarchyBar and Omarchy?" : "MarchyBar?"),
        "A terminal opens and this window closes. Your layouts are kept.",
        function() { root.close(); root.service.updateSystem(withOmarchy) }, "Update")
    })
  }
  function localPath(url) { return decodeURIComponent(String(url).replace(/^file:\/\//, "")) }

  Connections {
    target: root.service
    function onSnapshotChanged() {
      if (!root.draft && root.opened && root.model.presets.length) root.load(root.model.activePreset)
      if (!root.rulesDirty && !root.savingRules) {
        if (JSON.stringify(root.model.rules || []) !== root.rulesBaseline) root.loadRules()
        else root.rulesRevision = root.model.revision || ""
      }
      if (root.opened && root.draft) livePreview.start()
    }
  }
  onTabChanged: if (tab === 1) refreshApps()
  onDraftChanged: previewTimer.start()
  onPageIndexChanged: previewTimer.start()
  onPreviewWidthChanged: previewTimer.start()
  onModalActiveChanged: if (!modalActive && previousFocus) Qt.callLater(() => { if (root.previousFocus && !root.modalActive) root.previousFocus.forceActiveFocus() })
  Timer { id: noticeTimer; interval: 3500; onTriggered: root.notice = "" }
  Timer { id: presentTimer; interval: 200; onTriggered: root.call("editor.present", {}) }
  Timer { id: previewTimer; interval: 40; onTriggered: root.preview() }
  Timer { id: livePreview; interval: 400; onTriggered: root.preview() }

  FileDialog {
    id: fileDialog
    title: root.exporting ? "Export layout" : "Import layout"
    fileMode: root.exporting ? FileDialog.SaveFile : FileDialog.OpenFile
    nameFilters: ["MarchyBar layout (*.json)"]
    defaultSuffix: "json"
    onAccepted: {
      if (root.exporting) root.call("file.export", { id: root.draft.id, path: root.localPath(selectedFile) }, ok => { if (ok) root.notify("Exported") })
      else root.call("file.import", { path: root.localPath(selectedFile) }, (ok, p) => { if (ok) { root.load(p.id); root.notify("Imported " + p.name) } })
    }
  }

  FloatingWindow {
    id: window
    visible: root.opened
    title: "MarchyBar"
    implicitWidth: 1180
    implicitHeight: 800
    minimumSize: Qt.size(960, 640)
    color: Commons.Color.background
    onClosed: { root.close(); if (root.opened) Qt.callLater(() => { window.visible = true }) }
    readonly property bool listening: root.opened && !root.modalActive && !root.recordingKeys
    Shortcut { sequence: "Ctrl+S"; enabled: window.listening; onActivated: root.saveCurrent() }
    Shortcut { sequence: "Ctrl+Z"; enabled: window.listening && root.tab === 0; onActivated: root.undo() }
    Shortcut { sequence: "Ctrl+Shift+Z"; enabled: window.listening && root.tab === 0; onActivated: root.redo() }
    Shortcut { sequence: "Escape"; enabled: root.opened && !root.recordingKeys; onActivated: root.goBack() }

    ColumnLayout {
      enabled: !root.modalActive
      anchors { fill: parent; margins: Style.space(24); topMargin: Style.space(18) }
      spacing: Style.space(18)

      Item {
        Layout.fillWidth: true
        implicitHeight: tabRow.implicitHeight
        Row {
          anchors { left: parent.left; verticalCenter: parent.verticalCenter }
          spacing: Style.space(10)
          Glyph { text: Catalog.icons.touchbar; color: Commons.Color.accent; anchors.verticalCenter: parent.verticalCenter }
          Txt { text: "MarchyBar"; font.pixelSize: Style.font.title; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
        }
        Row {
          id: tabRow
          anchors.centerIn: parent
          spacing: Style.space(4)
          Repeater {
            model: root.tabs
            Btn { required property var modelData; required property int index; objectName: "tab-" + modelData.id; iconText: modelData.icon; text: modelData.label; horizontalPadding: Style.space(14); selected: root.tab === index; onClicked: if (root.commitFields()) root.tab = index }
          }
        }
        Btn {
          objectName: "status"
          anchors { right: parent.right; verticalCenter: parent.verticalCenter }
          text: "    " + Catalog.status(root.status).text
          tooltipText: root.model.reason || ""
          onClicked: if (root.commitFields()) root.tab = 2
          Rectangle { x: Style.space(11); anchors.verticalCenter: parent.verticalCenter; width: Style.space(8); height: width; radius: width / 2; color: root.statusColor }
        }
      }

      Rectangle {
        // The Touch Bar page has its own Set up button.
        readonly property bool packages: Boolean(root.service && root.service.missingPackages)
        objectName: "problem"
        visible: root.problem !== "" && (packages ? root.tab !== 2 : root.problem !== root.dismissedProblem)
        Layout.fillWidth: true
        implicitHeight: problemRow.implicitHeight + Style.space(14)
        radius: Style.cornerRadius
        color: Util.alpha(Commons.Color.urgent, 0.14)
        border.width: 1; border.color: Util.alpha(Commons.Color.urgent, 0.5)
        RowLayout {
          id: problemRow
          anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: Style.space(12); rightMargin: Style.space(6) }
          spacing: Style.space(10)
          Glyph { text: Catalog.icons.alert; color: Commons.Color.urgent }
          Txt { Layout.fillWidth: true; text: root.problem; wrapMode: Text.WordWrap; maximumLineCount: 3 }
          Btn { objectName: "installPackages"; visible: Boolean(root.service && root.service.missingPackages); text: "Set up"; bordered: true; onClicked: root.service.setupSystem() }
          Btn { objectName: "dismissProblem"; visible: !(root.service && root.service.missingPackages); iconText: Catalog.icons.close; tooltipText: "Dismiss"; onClicked: root.dismissedProblem = root.problem }
        }
      }

      StackLayout {
        Layout.fillWidth: true; Layout.fillHeight: true
        currentIndex: root.tab
        LayoutsPage { editor: root }
        AppsPage { editor: root }
        DevicePage { editor: root }
      }
    }

    Rectangle {
      objectName: "notice"
      visible: opacity > 0
      opacity: root.notice !== "" ? 1 : 0
      anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Style.space(36) }
      width: noticeText.implicitWidth + Style.space(32); height: noticeText.implicitHeight + Style.space(18)
      radius: Style.cornerRadius
      color: root.noticeUrgent ? Commons.Color.urgent : Commons.Color.foreground
      Behavior on opacity { NumberAnimation { duration: Style.duration(140) } }
      Txt { id: noticeText; property string last: ""; anchors.centerIn: parent; color: Commons.Color.background; font.bold: true; text: root.notice || last; onTextChanged: if (root.notice) last = root.notice }
    }

    Controls.Popup {
      anchors.centerIn: parent; width: parent.width; height: parent.height
      visible: root.modalActive
      modal: true; focus: true; padding: 0
      closePolicy: Controls.Popup.NoAutoClose
      background: Rectangle { color: Util.alpha(Commons.Color.background, 0.72) }
      onOpened: if (root.promptVisible) promptField.forceActiveFocus(); else cancelButton.forceActiveFocus()
      Rectangle {
        anchors.centerIn: parent
        width: Style.space(440); height: dialog.implicitHeight + Style.space(44)
        color: Commons.Color.background
        border.color: Util.alpha(Commons.Color.foreground, 0.3); border.width: 1
        radius: Style.cornerRadius
        Keys.onEscapePressed: root.dismissModal()
        ColumnLayout {
          id: dialog
          anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.space(22) }
          spacing: Style.space(12)
          Txt { text: root.promptVisible ? root.promptTitle : root.confirmTitle; font.bold: true; font.pixelSize: Style.font.heading; Layout.fillWidth: true; wrapMode: Text.WordWrap }
          Hint { visible: !root.promptVisible; text: root.confirmText; Layout.fillWidth: true; font.pixelSize: Style.font.body }
          KeyboardField { id: promptField; objectName: "promptField"; visible: root.promptVisible; Layout.fillWidth: true; text: root.promptValue; onKeyboardEdited: root.promptValue = text; onAccepted: root.acceptModal() }
          RowLayout {
            Layout.topMargin: Style.space(6)
            spacing: Style.space(8)
            Item { Layout.fillWidth: true }
            Btn { id: cancelButton; text: "Cancel"; onClicked: root.dismissModal() }
            PrimaryButton { objectName: "accept"; text: root.promptVisible ? root.promptLabel : root.confirmLabel; enabled: !root.promptVisible || root.promptValue.trim() !== ""; onClicked: root.acceptModal() }
          }
        }
      }
    }
  }
}
