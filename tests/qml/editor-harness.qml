import QtQuick
import Quickshell

ShellRoot {
  id: testCase
  property var fixture: ({schemaVersion:1,id:"test",name:"Test",description:"",defaultPage:"main",fnPage:null,pages:[{id:"main",name:"Main",widgets:[{id:"clock",type:"clock",weight:1},{id:"battery",type:"battery",weight:1}]}]})
  QtObject {
    id: backend
    property var snapshot: ({presets:[testCase.fixture],rules:[],settings:{},data:{},hardware:{},revision:"r1",widgetTypes:["button","slider","clock"],channels:["volume"]})
    property var lastRequest: null
    property bool editorOpen: false
    property string error: ""
    property string previewPath: ""
    property int frame: 0
    property var updates: []
    function updateSystem(withOmarchy) { updates = updates.concat([withOmarchy]) }
    function heartbeat() {}
    function request(method, params, callback, revision) {
      lastRequest = {method:method,params:params}
      if(method==="preview" && callback) callback(true,{boxes:[],geometry:{width:2170,height:60}})
      if(method==="preset.save" && callback) callback(true,params.preset)
      if(method==="settings.save" && callback) {
        snapshot=Object.assign({},snapshot,{settings:Object.assign({},snapshot.settings,params.settings)})
        callback(true,true)
      }
    }
  }
  Editor { id: editor; service:backend }
  function compare(a,b) { if(a!==b) throw new Error("Expected " + JSON.stringify(b) + ", got " + JSON.stringify(a)) }
  function verify(value) { if(!value) throw new Error("Assertion failed") }
  Timer {
    interval:150;running:true
    onTriggered: {
      try {
        for(var name of ["test_draftIsolationAndUndo","test_addAndMoveWidget","test_discardGuardAndSave","test_gestureIsOneUndoStep","test_removePageRepairsLinks","test_updateConfirmation"]) { testCase.init();testCase[name]();console.log("MARCHYBAR_QML_PASS",name) }
        console.log("MARCHYBAR_QML_ALL_PASSED")
      } catch(e) { console.error("MARCHYBAR_QML_FAILED",e.stack || String(e)) }
      Qt.quit()
    }
  }
  function init() { editor.draft=null;editor.savedDraft="";editor.load("test") }
  function test_draftIsolationAndUndo() {
    compare(editor.dirty,false)
    editor.widgetIndex=0
    editor.changeWidget("label","Changed")
    compare(editor.draft.pages[0].widgets[0].label,"Changed")
    compare(fixture.pages[0].widgets[0].label,undefined)
    compare(editor.dirty,true)
    editor.undo();compare(editor.dirty,false)
    editor.redo();compare(editor.draft.pages[0].widgets[0].label,"Changed")
  }
  function test_addAndMoveWidget() {
    editor.addWidget("slider")
    compare(editor.page.widgets.length,3)
    compare(editor.widget.channel,"volume")
    editor.moveWidget(editor.widgetIndex,0)
    compare(editor.page.widgets[0].type,"slider")
    compare(editor.widgetIndex,0)
  }
  function test_discardGuardAndSave() {
    editor.changeWidget("label","Changed")
    var called=false;editor.guard(()=>{called=true})
    compare(called,false);verify(editor.confirmAction!==null)
    editor.confirmAction();editor.confirmAction=null;compare(called,true);compare(editor.draft,null)
    editor.load("test");editor.changeWidget("label","Saved");editor.save();compare(editor.dirty,false)
  }
  function test_gestureIsOneUndoStep() {
    compare(editor.beginGesture(),true)
    for(var w of [1.25,1.5,2])editor.gestureWidget("weight",w)
    editor.endGesture()
    compare(editor.widget.weight,2);compare(editor.history.length,1)
    editor.undo();compare(editor.widget.weight,1);compare(editor.dirty,false)
  }
  function test_removePageRepairsLinks() {
    editor.mutate(d=>{d.pages.push({id:"extra",name:"Extra",widgets:[{id:"clock",type:"clock",weight:1}]});d.fnPage="extra";d.pages[0].widgets.push({id:"go",type:"button",weight:1,action:{type:"page",page:"extra"}})})
    editor.selectPage(1);editor.removePage();var action=editor.confirmAction;editor.confirmAction=null;action()
    compare(editor.draft.pages.length,1);compare(editor.draft.fnPage,null);compare(editor.draft.pages[0].widgets[2].action.page,"main")
  }
  function test_updateConfirmation() {
    editor.loadRules()
    editor.updateSystem(false)
    compare(backend.updates.length,0)
    compare(editor.confirmTitle,"Update MarchyBar?")
    editor.confirmAction=null
    compare(backend.updates.length,0)
    editor.updateSystem(false)
    var action=editor.confirmAction;editor.confirmAction=null;action()
    compare(JSON.stringify(backend.updates),"[false]")
    editor.changeWidget("label","Unsaved")
    editor.updateSystem(true)
    compare(editor.confirmTitle,"Discard your changes?")
    compare(backend.updates.length,1)
    action=editor.confirmAction;editor.confirmAction=null;action()
    compare(editor.confirmTitle,"Update MarchyBar and Omarchy?")
    compare(editor.dirty,false)
    action=editor.confirmAction;editor.confirmAction=null;action()
    compare(JSON.stringify(backend.updates),"[false,true]")
  }
}
