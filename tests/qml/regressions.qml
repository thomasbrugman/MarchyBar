import QtQuick
import Quickshell
import QtTest
import QtQuick.Window
import "editor"

ShellRoot {
  id: suite
  property var fixture: ({schemaVersion:1,id:"test",name:"Test",description:"",bundled:true,customized:true,defaultPage:"main",fnPage:null,pages:[{id:"main",name:"Main",widgets:[{id:"volume",type:"slider",channel:"volume",weight:2},{id:"keyboard",type:"slider",channel:"keyboard",weight:1},{id:"button",type:"button",weight:1,action:{type:"workspace",workspace:1}}]},{id:"other",name:"Other",widgets:[{id:"clock",type:"clock",weight:1}]}]})
  QtObject {
    id: backend
    property var snapshot: ({presets:[],rules:[],settings:{},data:{},hardware:{}})
    property var requests: []
    property var held: []
    property bool holdWrites: false
    property bool holdPreviews: false
    property bool rejectSettings: false
    property bool editorOpen: false
    property string error: ""
    property string previewPath: ""
    property int frame: 0
    property var controlService: null
    property int setups: 0
    function setupSystem() { setups++ }
    function heartbeat() {}
    function request(method, params, callback, revision) {
      if(controlService) { controlService.request(method,params,callback,revision);return }
      var h = {method:method,params:JSON.parse(JSON.stringify(params)),callback:callback,revision:revision === undefined ? snapshot.revision : revision}
      requests = requests.concat([h])
      if ((holdWrites && ["preset.save","rules.save","settings.save"].includes(method)) || (holdPreviews && method==="preview")) { held=held.concat([h]); return }
      finish(h)
    }
    function finish(h, success) {
      var next=JSON.parse(JSON.stringify(snapshot)), ok=success!==false, data=true
      if (["preset.restore","preset.delete","preset.save","rules.save","settings.save"].includes(h.method)) ok=ok && h.revision===snapshot.revision
      if(h.method==="settings.save" && rejectSettings) ok=false
      if(ok) {
        if(h.method==="apps.list") data={apps:[{id:"firefox",name:"Firefox",pattern:"*firefox*",running:true},{id:"spotify",name:"Spotify",pattern:"*spotify*",running:false}]}
        if(h.method==="preset.save") { next.presets=next.presets.map(p=>p.id===h.params.preset.id?h.params.preset:p); data=h.params.preset }
        if(h.method==="rules.save") next.rules=h.params.rules
        if(h.method==="settings.save") Object.assign(next.settings,h.params.settings)
        if(h.method==="preview") data={boxes:h.params.preset.pages.find(p=>p.id===h.params.page).widgets.map((w,i)=>({id:w.id,x:i*700,w:700}))}
        if(h.method.endsWith(".save")) { next.revision="r"+(Number(snapshot.revision.slice(1))+1);snapshot=next }
      }
      error=ok?"":"Rejected write"
      if(h.callback) h.callback(ok,ok?data:error)
    }
    function release(ok) { var h=held[0];held=held.slice(1);finish(h,ok) }
  }
  Editor { id: editor; service:backend }
  QuickPanel { id: panel; width: 300; height: 400; service: backend }
  ServiceHarness { id: service }
  QtObject {
    id: shellMock
    property int summons: 0
    property int hides: 0
    function summon(id,payload) { summons++;editor.open(payload) }
    function hide(id) { hides++;editor.close() }
  }
  TestCase {
    id: tests
    name: "MarchyBarRegressions"
    when: false
    function compare(actual,expected) { if(actual!==expected) throw new Error("Expected "+JSON.stringify(expected)+", got "+JSON.stringify(actual)) }
    function verify(value) { if(!value) throw new Error("Assertion failed") }
    function child(item, predicate) {
      if(predicate(item)) return item
      for(var c of (item.children || [])) { var found=child(c,predicate);if(found)return found }
      return null
    }
    function content() { return editor.view.Window.window.contentItem }
    function named(name) { return child(content(),x=>x.objectName===name) }
    function type(item,text) { item.forceActiveFocus();keyClick(Qt.Key_A,Qt.ControlModifier);if(!text.length)keyClick(Qt.Key_Backspace);for(var i=0;i<text.length;i++)keyClick(text[i]) }
    function click(item) { mouseClick(item,item.width/2,item.height/2) }
    function select(d,value) {
      d.open();wait(10)
      var at=d.options.findIndex(o=>o.value===value);verify(at>=0)
      for(var i=0;i<d.options.length;i++)keyClick(Qt.Key_Up)
      for(var j=0;j<at;j++)keyClick(Qt.Key_Down)
      keyClick(Qt.Key_Return);wait(10)
    }
    function writes(method) { return backend.requests.filter(r=>r.method===method) }
    function tiles() { var found=[];function collect(x) { if(x.objectName==="tile")found.push(x);for(var c of x.children || [])collect(c) };collect(content());return found.sort((a,b)=>a.index-b.index) }
    function workspaceField() { editor.widgetIndex=2;wait(10);return named("workspaceNumber") }
    function init() {
      editor.confirmAction=null;editor.promptVisible=false;editor.draft=null;editor.savedDraft="";editor.ruleDraft=[];editor.rulesBaseline="[]"
      backend.controlService=null;backend.holdWrites=false;backend.holdPreviews=false;backend.rejectSettings=false;backend.held=[];backend.requests=[];backend.error=""
      backend.snapshot={presets:[editor.copy(suite.fixture),Object.assign(editor.copy(suite.fixture),{id:"second",name:"Second",bundled:false})],rules:[{id:"browser",name:"Web browsers",enabled:true,app:"*firefox*",title:"",preset:"test"}],settings:{automatic:true,pinnedPreset:null,brightness:128,dimAfter:30,offAfter:3600,defaultPreset:"test"},data:{},hardware:{supported:true,t2Kernel:true,broker:true},status:"disabled",revision:"r1",widgetTypes:["button","slider","clock"],channels:["volume","brightness","keyboard"]}
      editor.tab=0;editor.load("test");editor.loadRules();editor.open();tests.parent=content();wait(30)
      service.shell=shellMock;service.pending={};service.connected=false;service.editorOpen=false;shellMock.summons=0;shellMock.hides=0
      editor.recordingKeys=false;editor.clearFields();editor.load("test")
    }
    function test_issue1_menuToggle() {
      service.receive(JSON.stringify({event:"openEditor"}));service.editorOpen=true
      service.receive(JSON.stringify({event:"openEditor"}))
      compare(shellMock.summons,1);compare(shellMock.hides,1);compare(editor.opened,false)
      wait(220);compare(writes("editor.present").length,0)
    }
    function test_issue1_dirtyToggle() {
      editor.mutate(d=>d.name="Unsaved");service.editorOpen=true;service.receive(JSON.stringify({event:"openEditor"}))
      compare(shellMock.hides,1);verify(editor.opened);verify(editor.confirmAction!==null);compare(editor.draft.name,"Unsaved")
      keyClick(Qt.Key_Escape);verify(editor.opened);verify(!editor.confirmAction);verify(!editor.modalActive)
    }
    function test_issue4_presetAck() {
      backend.holdWrites=true;editor.mutate(d=>d.name="Submitted A");editor.save();editor.mutate(d=>d.name="Unsaved B");backend.release()
      compare(backend.snapshot.presets[0].name,"Submitted A");compare(editor.draft.name,"Unsaved B");verify(editor.dirty)
      var switched=false;editor.guard(()=>{switched=true});compare(switched,false)
    }
    function test_issue4_rulesAck() {
      backend.holdWrites=true;editor.editRule(0,"title","Submitted A");named("saveRules").clicked();editor.editRule(0,"title","Unsaved B");backend.release()
      compare(backend.snapshot.rules[0].title,"Submitted A");compare(editor.ruleDraft[0].title,"Unsaved B");verify(editor.rulesDirty)
    }
    function test_issue4_navigation_data() { return [{tag:"other",id:"second"},{tag:"same",id:"test"}] }
    function test_issue4_navigation(data) {
      backend.holdWrites=true;editor.mutate(d=>d.name="Submitted A");editor.save();editor.load(data.id);editor.mutate(d=>d.name="New draft")
      var baseline=editor.savedDraft,revision=editor.editRevision;backend.release()
      compare(editor.savedDraft,baseline);compare(editor.editRevision,revision);compare(editor.draft.name,"New draft");verify(editor.dirty)
    }
    function test_issue4_rulesReload() {
      backend.holdWrites=true;editor.editRule(0,"title","Submitted A");editor.saveRules();editor.loadRules();editor.editRule(0,"title","New draft")
      var baseline=editor.rulesBaseline;backend.release();compare(editor.rulesBaseline,baseline);compare(editor.ruleDraft[0].title,"New draft");verify(editor.rulesDirty)
    }
    function test_issue4_pendingTextAndFailure() {
      backend.holdWrites=true;editor.mutate(d=>d.name="Submitted A");editor.save();backend.release(false);verify(editor.dirty)
      editor.save();var f=workspaceField();type(f,"9");backend.release();verify(editor.dirty);compare(f.text,"9")
      editor.save();backend.release();compare(editor.dirty,false);compare(backend.snapshot.presets[0].pages[0].widgets[2].action.workspace,9)
    }
    function test_issue4_rulesTypingAfterSend() {
      editor.tab=1;editor.editRule(0,"title","Submitted A");wait(10);backend.holdWrites=true;editor.saveRules()
      var f=named("ruleTitle");type(f,"Unsaved B");backend.release();compare(f.text,"Unsaved B");verify(f.activeFocus);verify(editor.rulesDirty)
      compare(editor.editedRules[0].title,"Unsaved B");compare(backend.snapshot.rules[0].title,"Submitted A")
    }
    function test_issue9_reset_data() { return [{tag:"restore",id:"test"},{tag:"delete",id:"second"}] }
    function test_issue9_reset(data) {
      editor.load(data.id);editor.resetLayout()
      var next=editor.copy(backend.snapshot);next.revision="r2";next.presets[0].name="Concurrent override";backend.snapshot=next
      editor.acceptModal()
      var req=writes("preset.restore").concat(writes("preset.delete"))[0];compare(req.revision,"r1");compare(backend.error,"Rejected write");compare(backend.snapshot.presets[0].name,"Concurrent override")
    }
    function test_issue9_unchanged_data() { return test_issue9_reset_data() }
    function test_issue9_unchanged(data) {
      editor.load(data.id);editor.resetLayout();editor.acceptModal();compare(backend.error,"")
      var req=writes(data.id==="test"?"preset.restore":"preset.delete")[0];compare(req.revision,"r1")
    }
    function test_issue10_disconnectedCallback() { var called=false;service.request("settings.save",{},ok=>{called=true;compare(ok,false)});verify(called) }
    function test_issue10_rejectedSetting() {
      editor.tab=2;wait(10);var d=named("dimAfter");compare(d.value,"30")
      backend.rejectSettings=true;select(d,"60");compare(d.value,"30")
      backend.rejectSettings=false;select(d,"60");compare(d.value,"60");compare(backend.snapshot.settings.dimAfter,60)
    }
    function test_brightness() {
      editor.tab=2;wait(10);var s=named("brightness");compare(s.value,50)
      mousePress(s,s.width*0.25,s.height/2);compare(writes("settings.save").length,0)
      mouseMove(s,s.width*0.75,s.height/2);mouseRelease(s,s.width*0.75,s.height/2)
      compare(writes("settings.save").length,1);verify(Math.abs(s.value-75)<=2)
      backend.rejectSettings=true;var before=s.value;mouseClick(s,s.width*0.25,s.height/2);compare(s.liveValue,before)
    }
    function test_handEditedDurationStays() {
      var next=editor.copy(backend.snapshot);next.settings.dimAfter=45;backend.snapshot=next;editor.tab=2;wait(10)
      var d=named("dimAfter");compare(d.value,"45");compare(d.currentLabel(),"45 seconds")
    }
    function test_issue15_pendingRules() {
      editor.editRule(0,"title","Docs");editor.saveRules();editor.tab=1;wait(10);var f=named("ruleTitle");type(f,"Pending text")
      var revision=editor.rulesRevision,next=editor.copy(backend.snapshot);next.rules[0].title="External change";next.revision="r9";backend.snapshot=next;wait(10)
      compare(f.text,"Pending text");verify(f.activeFocus);verify(editor.rulesDirty);compare(editor.rulesRevision,revision)
    }
    function test_issue15_telemetryAndCleanRefresh() {
      editor.editRule(0,"title","Docs");editor.saveRules();editor.tab=1;wait(10)
      var f=named("ruleTitle");type(f,"Pending");var next=editor.copy(backend.snapshot);next.data.cpu=25;next.revision="r8";backend.snapshot=next
      compare(f.text,"Pending");verify(f.activeFocus)
      editor.loadRules();next=editor.copy(backend.snapshot);next.rules[0].title="External";next.revision="r9";backend.snapshot=next;wait(10)
      compare(named("ruleTitle").text,"External");compare(editor.rulesRevision,"r9");compare(editor.rulesDirty,false)
    }
    function test_issue20_modal() {
      var f=named("layoutName");type(f,"Name before dialog");keyClick(Qt.Key_Escape);verify(editor.confirmAction!==null)
      keyClick(Qt.Key_A,Qt.ControlModifier);keyClick(Qt.Key_X);keyClick(Qt.Key_S,Qt.ControlModifier)
      compare(editor.draft.name,"Name before dialog");compare(writes("preset.save").length,0);verify(!f.activeFocus)
    }
    function test_issue20_modalKeysAndRestore() {
      var f=named("layoutName");type(f,"Local name");keyClick(Qt.Key_Escape);wait(10)
      var before=JSON.stringify(editor.draft), requests=writes("preset.save").length
      for(var i=0;i<8;i++) { keyClick(Qt.Key_Tab);verify(content().Window.window.activeFocusItem!==f) }
      keyClick(Qt.Key_Backtab);keyClick(Qt.Key_Z,Qt.ControlModifier);keyClick(Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier);keyClick(Qt.Key_S,Qt.ControlModifier)
      compare(JSON.stringify(editor.draft),before);compare(writes("preset.save").length,requests)
      keyClick(Qt.Key_Escape);wait(10);verify(!editor.confirmAction);verify(!editor.modalActive);verify(f.activeFocus);compare(editor.draft.name,"Local name")
    }
    function test_issue20_promptAndKeyboardButtons() {
      var called="";editor.prompt("Name","Initial",v=>{called=v});wait(10);var f=named("layoutName")
      keyClick(Qt.Key_S,Qt.ControlModifier);keyClick(Qt.Key_Z,Qt.ControlModifier);compare(writes("preset.save").length,0);verify(!f.activeFocus)
      type(named("promptField"),"New name");keyClick(Qt.Key_Return);compare(called,"New name")
      var continued=false;editor.confirm("Continue?","Test",()=>{continued=true});wait(10)
      keyClick(Qt.Key_Tab);keyClick(Qt.Key_Space);verify(continued);verify(!editor.confirmAction)
    }
    function test_issue21_fields_data() { return [{tag:"workspace",kind:"workspace",text:"9",valid:true},{tag:"invalidWorkspace",kind:"workspace",text:"0",valid:false},{tag:"emptyWorkspace",kind:"workspace",text:"",valid:false},{tag:"command",kind:"command",text:"echo 'two words'",valid:true},{tag:"openQuote",kind:"command",text:"echo 'two",valid:false},{tag:"emptyCommand",kind:"command",text:"",valid:false}] }
    function test_issue21_fields(data) {
      editor.widgetIndex=2
      if(data.kind==="command")editor.changeWidget("action",{type:"command",argv:["old"]})
      wait(10);var f=named(data.kind==="command"?"commandLine":"workspaceNumber")
      type(f,data.text);keyClick(Qt.Key_S,Qt.ControlModifier)
      compare(writes("preset.save").length,data.valid?1:0)
      if(!data.valid) { verify(editor.dirty);verify(f.activeFocus);compare(f.text,data.text);return }
      var widget=writes("preset.save")[0].params.preset.pages[0].widgets[2]
      if(data.kind==="workspace")compare(widget.action.workspace,9);else compare(JSON.stringify(widget.action.argv),'["echo","two words"]')
      compare(editor.dirty,false)
    }
    function test_issue25_allSelectors() {
      click(named("channel-brightness"));compare(editor.widget.channel,"brightness");compare(editor.widget.label,"Display")
      editor.undo();compare(editor.widget.channel,"volume");verify(named("channel-volume").selected);editor.redo();verify(named("channel-brightness").selected)
      editor.load("second");verify(named("channel-volume").selected)
      editor.widgetIndex=2;wait(10);var d=named("tapType");select(d,"media");compare(editor.widget.action.type,"media");editor.undo();compare(editor.widgetIndex,2);compare(d.value,"workspace")
      d=named("holdType");compare(d.value,"");select(d,"command");compare(editor.widget.holdAction.type,"command");select(d,"");compare(editor.widget.holdAction,undefined);compare(d.value,"")
    }
    function test_pageRoles() {
      editor.selectPage(1);editor.setFirstPage();compare(editor.draft.defaultPage,"other")
      editor.toggleFnPage();compare(editor.draft.fnPage,"other");editor.toggleFnPage();compare(editor.draft.fnPage,null)
    }
    function test_issue26_bounds() { editor.moveWidget(11,0);compare(editor.page.widgets.length,3);verify(editor.page.widgets[0]!==undefined) }
    function test_issue26_tilesFollowPage() {
      compare(tiles().length,3);editor.selectPage(1);wait(10);compare(tiles().length,1);editor.undo()
      editor.load("second");wait(10);compare(tiles().length,3)
    }
    function test_issue26_mouseDrag() {
      var tile=tiles()[0],start=editor.page.widgets[0].id,width=tile.width
      mousePress(tile,10,tile.height/2);editor.preview();wait(10);compare(tiles()[0],tile)
      mouseMove(tile,width*1.3,tile.height/2);mouseRelease(tile,10,tile.height/2)
      compare(editor.page.widgets[1].id,start);compare(editor.page.widgets.length,3);compare(editor.history.length,1)
      // A press that hardly moves selects and does not reorder.
      tile=tiles()[2];mousePress(tile,10,10);mouseMove(tile,13,10);mouseRelease(tile,13,10);compare(editor.widgetIndex,2);compare(editor.history.length,1)
    }
    function test_resizeByEdge() {
      wait(10);var tile=tiles()[0],before=tile.width,handle=child(tile,x=>x.objectName==="resizeHandle");verify(handle.visible)
      mousePress(handle,5,20);mouseMove(handle,-60,20);mouseMove(handle,-70,20);mouseRelease(handle,0,20)
      verify(tile.width<before-30);verify(editor.widget.weight<2);compare(editor.history.length,1)
      editor.undo();compare(editor.widget.weight,2);verify(Math.abs(tile.width-before)<1)
    }
    function test_tileKeys() {
      var t=named("tiles");t.forceActiveFocus();keyClick(Qt.Key_Right);compare(editor.widgetIndex,1)
      keyClick(Qt.Key_Right,Qt.ControlModifier);compare(editor.page.widgets[2].id,"keyboard");compare(editor.widgetIndex,2)
      keyClick(Qt.Key_Delete);compare(editor.page.widgets.length,2);verify(t.activeFocus)
    }
    function test_recordKeys() {
      editor.widgetIndex=2;editor.changeWidget("action",{type:"key",key:"Return",modifiers:[]});wait(10)
      var r=named("recordKeys");click(r);verify(editor.recordingKeys)
      keyClick(Qt.Key_S,Qt.ControlModifier);compare(editor.recordingKeys,false)
      compare(JSON.stringify(editor.widget.action),'{"type":"key","key":"s","modifiers":["ctrl"]}');compare(writes("preset.save").length,0)
      click(r);keyClick(Qt.Key_Escape);compare(editor.widget.action.key,"Escape");verify(editor.opened);verify(!editor.modalActive)
    }
    function test_fullPage() {
      for(var i=0;i<20;i++)editor.addWidget("media")
      verify(editor.page.widgets.length<9);verify(editor.noticeUrgent)
      editor.mutate(d=>{for(var i=0;i<8;i++)d.pages[0].widgets.push({id:"m"+i,type:"media",weight:1})});wait(10)
      compare(tiles().length,editor.page.widgets.length);verify(tiles().every(t=>t.width>0 && t.x+t.width<=t.parent.width+1))
    }
    function test_review_selectionPaths_data() {
      var rows=[];for(var path of ["tile","page","add","move","undo","tab"])for(var valid of [true,false])rows.push({tag:path+(valid?" valid":" invalid"),path:path,valid:valid});return rows
    }
    function test_review_selectionPaths(data) {
      if(data.path==="undo")editor.mutate(d=>d.name="Renamed")
      var f=workspaceField();type(f,data.valid?"9":"0")
      click(data.path==="tile"?tiles()[1]:named({page:"page-1",add:"add-clock",move:"moveLeft",undo:"undo",tab:"tab-apps"}[data.path]))
      if(!data.valid) {
        compare(editor.tab,0);compare(editor.pageIndex,0);compare(editor.widgetIndex,2);compare(editor.page.widgets.length,3);compare(editor.page.widgets[2].action.workspace,1)
        compare(f.text,"0");verify(editor.dirty);verify(f.activeFocus)
      } else {
        compare(editor.draft.pages[0].widgets.find(w=>w.id==="button").action.workspace,data.path==="undo"?1:9)
        if(data.path==="page")compare(editor.pageIndex,1)
        if(data.path==="tile")compare(editor.widgetIndex,1)
        if(data.path==="add")compare(editor.page.widgets.length,4)
        if(data.path==="move")compare(editor.page.widgets[1].id,"button")
        if(data.path==="tab")compare(editor.tab,1)
      }
    }
    function test_review_actionSelectionBlocked() {
      var f=workspaceField(),d=named("tapType");type(f,"0");select(d,"media")
      compare(editor.widget.action.type,"workspace");compare(d.value,"workspace");compare(f.text,"0");verify(f.activeFocus)
    }
    function test_review_cleanRulesRevision_data() { return [{tag:"settings",method:"settings.save"},{tag:"preset",method:"preset.save"}] }
    function test_review_cleanRulesRevision(data) {
      if(data.method==="settings.save")backend.request(data.method,{settings:{dimAfter:40}})
      else { editor.mutate(d=>d.name="Saved preset");editor.save() }
      compare(editor.rulesRevision,"r2")
      editor.editRule(0,"title","After save");editor.saveRules();compare(backend.error,"");compare(backend.snapshot.rules[0].title,"After save")
    }
    function test_review_dirtyRulesRevision() {
      editor.editRule(0,"title","Local rule");backend.request("settings.save",{settings:{dimAfter:40}})
      compare(editor.rulesRevision,"r1");editor.saveRules();compare(backend.error,"Rejected write");verify(editor.rulesDirty);compare(editor.editedRules[0].title,"Local rule")
    }
    function test_review_pendingRulesRevision() {
      editor.editRule(0,"title","Submitted");backend.holdWrites=true;editor.saveRules()
      editor.editRule(0,"title","");verify(!editor.rulesDirty)
      var next=editor.copy(backend.snapshot);next.revision="r2";backend.snapshot=next
      compare(editor.rulesRevision,"r1");backend.release();compare(backend.error,"Rejected write");compare(editor.rulesRevision,"r1")
    }
    function test_review_rejectedDefault_data() { return [{tag:"rejected",disconnected:false},{tag:"disconnected",disconnected:true}] }
    function test_review_rejectedDefault(data) {
      editor.tab=1;wait(10);var d=named("defaultPreset")
      backend.rejectSettings=true;if(data.disconnected)backend.controlService=service
      select(d,"second");compare(d.modelValue,"test");compare(d.value,"test");compare(backend.snapshot.settings.defaultPreset,"test")
      backend.controlService=null;backend.rejectSettings=false;select(d,"second");compare(d.value,"second");compare(backend.snapshot.settings.defaultPreset,"second")
    }
    function test_review_pendingDefault_data() { return [{tag:"success",ok:true},{tag:"failure",ok:false}] }
    function test_review_pendingDefault(data) {
      editor.tab=1;wait(10);var d=named("defaultPreset")
      backend.holdWrites=true;select(d,"second");verify(!d.enabled);compare(d.value,"test")
      backend.release(data.ok);verify(d.enabled);compare(d.value,data.ok?"second":"test")
      var next=editor.copy(backend.snapshot);next.settings.defaultPreset=data.ok?"test":"second";backend.snapshot=next
      compare(d.value,next.settings.defaultPreset)
    }
    function test_review_defaultDisconnectAfterSend() {
      editor.tab=1;wait(10);var d=named("defaultPreset")
      backend.controlService=service;service.connected=true;service.transport=transportFactory.createObject(service)
      select(d,"second");verify(!d.enabled);service.reconnect();verify(d.enabled);compare(d.value,"test");compare(backend.snapshot.settings.defaultPreset,"test")
      backend.controlService=null
    }
    function test_addAndRemoveRule() {
      editor.tab=1;wait(10);click(named("addRule"));compare(editor.editedRules.length,2);compare(editor.editedRules[1].app,"*")
      editor.removeRule(1);compare(editor.rulesDirty,false)
    }
    function test_appPicker_choose() {
      editor.tab=1;wait(10);var d=named("ruleApp");verify(d!==null);d.open();wait(10)
      for(var c of "spot")keyClick(c)
      compare(d.shown.length,1);keyClick(Qt.Key_Return);wait(10)
      compare(editor.ruleDraft[0].app,"*spotify*");compare(editor.ruleDraft[0].name,"Spotify")
    }
    function test_appPicker_custom() {
      editor.tab=1;wait(10);editor.setRuleApp(0,editor.customAppPattern);wait(10);verify(editor.promptVisible)
      type(named("promptField"),"*.foo*");keyClick(Qt.Key_Return);wait(10);compare(editor.ruleDraft[0].app,"*.foo*")
    }
    function test_appRule_movesAboveItsGroup() {
      editor.tab=1;wait(10);editor.addRule();editor.setRuleApp(1,"*firefox*")
      compare(editor.editedRules[0].app,"*firefox*");compare(editor.editedRules[1].id,"browser");verify(/Web browsers/.test(editor.notice))
      editor.addRule();editor.setRuleApp(2,"*slack*");compare(editor.editedRules[2].app,"*slack*")
    }
    function test_openOnPage() { editor.open('{"page":"device"}');compare(editor.tab,2);editor.open("{}");compare(editor.tab,2);editor.open("not json");compare(editor.tab,2) }
    function test_followApps() {
      var next=editor.copy(backend.snapshot);next.activePreset="test";next.settings.automatic=true;next.settings.pinnedPreset=null;backend.snapshot=next
      click(named("followApps"));compare(writes("preset.apply")[0].params.id,"test")
      next=editor.copy(next);next.settings.pinnedPreset="test";backend.snapshot=next;click(named("followApps"));compare(writes("automatic").length,1)
    }
    function test_setupSteps() {
      var next=editor.copy(backend.snapshot);next.status="setup-required";next.hardware={supported:true,t2Kernel:true,broker:false,helperPackage:false,model:"MacBookPro16,1"};backend.snapshot=next
      editor.tab=2;wait(10);compare(editor.previewWidth,2008);verify(named("setUp").visible);verify(!named("deviceSwitch").visible);click(named("setUp"));compare(backend.setups,1)
      wait(3200);verify(backend.requests.some(r=>r.method==="hardware.refresh"))
      next=editor.copy(next);next.hardware.t2Kernel=false;backend.snapshot=next;verify(!named("setUp").enabled)
      next=editor.copy(next);next.hardware.t2Kernel=true;next.hardware.helperPackage=true;backend.snapshot=next;verify(named("setUp").visible)
      next=editor.copy(next);next.hardware.broker=true;next.status="disabled";backend.snapshot=next;verify(named("deviceSwitch").visible);click(named("deviceSwitch"));compare(writes("hardware.enable").length,1)
    }
    function test_quickPanel() {
      panel.cursor=-1;var next=editor.copy(backend.snapshot);next.activePreset="test";next.settings.automatic=true;backend.snapshot=next
      verify(child(panel,x=>x.objectName==="quick-auto").selected)
      panel.moveRequested(0,1);panel.moveRequested(0,1);panel.returnRequested();compare(writes("preset.apply")[0].params.id,"test")
      panel.choose(0);compare(writes("automatic").length,1)
    }
  }
  Component { id:transportFactory; QtObject { property bool connected:true; function write(data) {} function flush() {} } }
  Timer {
    interval:100;running:true
    onTriggered: {
      var failures=0, count=0
      for(var name of Object.keys(tests).filter(n=>n.startsWith("test_")&&!n.endsWith("_data")).sort()) {
        var rows=typeof tests[name+"_data"]==="function"?tests[name+"_data"]():[{}]
        for(var row of rows) {
          count++
          try { tests.init();tests[name](row);console.log("PASS",name,row.tag || "") }
          catch(e) { failures++;console.error("FAIL!",name,row.tag || "",String(e),e.stack || "") }
        }
      }
      console.log("RESULT",count-failures,"passed",failures,"failed")
      if(!failures)console.log("MARCHYBAR_QML_ALL_PASSED")
      Qt.quit()
    }
  }
}
