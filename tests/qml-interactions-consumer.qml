// OFFSCREEN ONLY: real consumers and Service/locales; every request is inert.
import QtQuick
import QtTest
import QtQuick.Controls as Controls
import qs.Commons as Commons
import ".." as Vpn
import "../ui" as VpnUi
import "../lib/Contrast.js" as Contrast
Rectangle {
  id: fixture
  width: 540; height: 640
  color: Commons.Color.background
  property string locale: "en"
  property string tab: "apps"
  property string suite: ""
  property string capture: ""
  property string theme: "catppuccin-latte"
  property string stateName: "disconnected"
  property var sessionTelemetry: null
  property bool serverBusy: false
  property bool serverAutoSelectAvailable: false
  property bool serverAutoConnectAvailable: false
  property int captureDelay: 400
  property int settleDelay: 180
  property bool reducedMotion: false
  property string motionOutputPrefix: ""
  property bool scrollBottom: false
  property var controlOverlay: Controls.Overlay.overlay
  property bool previewReady: false
  property var messages: []
  property string failNext: ""
  property string holdMethod: ""
  property var held: null
  property var lastParams: ({})
  property string lastCancelId: ""
  property string route: "split"
  property string appRule: "include"
  property string configRevision: "fixture"
  property var includes: ["chromium"]
  property var excludes: ["thunderbird"]
  property string selectedServer: "manual"
  property string selectedProfile: "one"
  property string selectedCustom: "one"
  property string rulesText: "DOMAIN,example.invalid,proxy"
  property string priority: "toggles_first"
  property var savedSettings: ({mtu:1420,ipv6Enabled:false,strictRoute:false,strictDns:false,dnsMode:"vpn_only",bypassRussianTraffic:true,blockAds:false,dnsLeakLockdown:false,routeExcludeAddress:["192.168.0.0/16"]})
  property var subscriptions: [{id:"one",name:"Example subscription (fixture)",serverCount:2,enabled:true}]
  property var servers: [{id:"manual",name:"Frankfurt 1",protocol:"vless",source:"manual",removable:true,latencyMs:42},
                         {id:"sub",name:"Subscription server (fixture)",protocol:"shadowsocks",source:"subscription",subscriptionId:"one",removable:false}]
  property var configs: [{id:"one",name:"Configuration A (fixture)"},{id:"two",name:"Configuration B (fixture)"}]
  property var profiles: [{id:"one",name:"Profile A (fixture)"},{id:"two",name:"Profile B (fixture)"}]
  property var free: [{id:"free",name:"Free server (fixture)",protocol:"vless",latencyMs:null}]
  property var appRecords: [
    {name:"chatgpt",displayName:"ChatGPT",icon:"chatgpt",desktopId:"chatgpt.desktop"},
    {name:"chromium",displayName:"Chromium",icon:"chromium",desktopId:"chromium.desktop"},
    {name:"steam",displayName:"Steam",icon:"steam",desktopId:"steam.desktop"},
    {name:"com.discordapp.Discord",displayName:"Discord",icon:"com.discordapp.Discord",desktopId:"com.discordapp.Discord.desktop"},
    {name:"dropbox",displayName:"Dropbox",icon:"dropbox",desktopId:"dropbox.desktop"},
    {name:"nvim",displayName:"Neovim",icon:"nvim",desktopId:"nvim.desktop"},
    {name:"thunderbird",displayName:"Thunderbird",icon:"org.mozilla.Thunderbird",desktopId:"org.mozilla.Thunderbird.desktop"},
    {name:"bash"},{name:"cat"},{name:"at-spi-bus-launcher"},{name:"codex"},{name:"bwrap"}]
  function find(item, predicate) {
    if (predicate(item)) return item
    var children = item.children || []
    for (var i=0;i<children.length;i++) { var found=find(children[i],predicate); if(found) return found }
    return null
  }
  function all(item, predicate, list) {
    if (predicate(item)) list.push(item)
    var children=item.children || []
    for(var i=0;i<children.length;i++) all(children[i],predicate,list)
    return list
  }
  function snapshot() {
    var capabilities = {connect:fixture.stateName !== "connected",superStrict:true}
    if (fixture.serverAutoSelectAvailable) capabilities.serverAutoSelect = true
    if (fixture.serverAutoConnectAvailable) capabilities.serverAutoConnect = true
    return {state:fixture.stateName,busy:fixture.serverBusy,telemetry:fixture.sessionTelemetry,revision:fixture.configRevision,activeServer:(fixture.servers.find(function(x){return x.id===fixture.selectedServer}) || {name:fixture.selectedServer}).name,routingMode:fixture.route,routingAppsMode:fixture.appRule,configMode:"generated",superStrictMode:fixture.savedSettings.superStrictMode===true,superStrictState:"network_blocked",capabilities:capabilities}
  }
  function complete(request, forcedError) {
    var method=request.method, p=request.params, result=fixture.snapshot(), error=null
    if (forcedError) error=typeof forcedError === "object" ? forcedError : {code:"invalid_argument",message:"Fixture rejected input"}
    if (!error) switch(method) {
      case "snapshot": break
      case "connect": fixture.stateName="connected";result=fixture.snapshot();break
      case "servers.autoConnect": fixture.selectedServer="sub";fixture.stateName="connected";result=fixture.snapshot();break
      case "disconnect": fixture.stateName="disconnected";result=fixture.snapshot();break
      case "cancel":
        result={cancelled:!!fixture.held && fixture.held.id===p.id}
        if (result.cancelled) Qt.callLater(function(){fixture.release({code:"cancelled",message:"Fixture cancelled"})})
        break
      case "servers.list": result={items:fixture.servers.map(function(x) {return Object.assign({},x,{selected:x.id===fixture.selectedServer})}),total:fixture.servers.length};break
      case "servers.select": fixture.selectedServer=p.id;result=fixture.snapshot();break
      case "servers.autoSelect": fixture.selectedServer="sub";result=fixture.snapshot();break
      case "servers.import": fixture.servers=fixture.servers.concat([{id:"imported",name:"Imported server (fixture)",protocol:"vless",source:"manual",removable:true}]);break
      case "servers.remove": fixture.servers=fixture.servers.filter(function(x){return x.id!==p.id});break
      case "servers.test": result={id:p.id,reachable:true,latencyMs:42};break
      case "servers.verify": result={id:p.id,ok:true,latencyMs:42};break
      case "subscriptions.list": result={items:fixture.subscriptions,total:fixture.subscriptions.length};break
      case "subscriptions.add": fixture.subscriptions=fixture.subscriptions.concat([{id:"added",name:p.name,enabled:true,serverCount:0}]);break
      case "subscriptions.enable": fixture.subscriptions=fixture.subscriptions.map(function(x){return x.id===p.id?Object.assign({},x,{enabled:p.enabled}):x});break
      case "subscriptions.remove": fixture.subscriptions=fixture.subscriptions.filter(function(x){return x.id!==p.id});break
      case "subscriptions.refresh": break
      case "apps.list": result={include:fixture.includes,exclude:fixture.excludes,runningApps:fixture.appRecords};break
      case "apps.set": if(p.mode==="include") fixture.includes=p.names;else fixture.excludes=p.names;break
      case "routing.set": fixture.route=p.routingMode;fixture.appRule=p.routingAppsMode;result=fixture.snapshot();break
      case "profiles.list": result={items:fixture.profiles.map(function(x){return Object.assign({},x,{selected:x.id===fixture.selectedProfile})})};break
      case "profiles.select": fixture.selectedProfile=p.ids[0];break
      case "profiles.refresh": break
      case "rules.get": result={text:fixture.rulesText,priority:fixture.priority};break
      case "rules.set": fixture.rulesText=p.text;fixture.priority=p.priority;break
      case "rules.import": fixture.rulesText="DOMAIN,imported.invalid,proxy";break
      case "rules.export": result={text:p.format==="csv"?"domain,example.invalid,proxy":'{"rules":[]}'};break
      case "settings.get": result=fixture.savedSettings;break
      case "settings.set": fixture.savedSettings=Object.assign({},fixture.savedSettings,p.values);result=fixture.snapshot();break
      case "custom.list": result={items:fixture.configs.map(function(x){return Object.assign({},x,{selected:x.id===fixture.selectedCustom})})};break
      case "custom.import": fixture.configs=fixture.configs.concat([{id:"imported",name:p.name}]);break
      case "custom.select": fixture.selectedCustom=p.id;break
      case "custom.remove": fixture.configs=fixture.configs.filter(function(x){return x.id!==p.id});break
      case "free.list": result={items:fixture.free,total:fixture.free.length};break
      case "free.refresh": break
      case "free.test": result={id:p.id,reachable:true,latencyMs:42};break
      case "free.verify": result={id:p.id,ok:true,latencyMs:42};break
      case "free.apply": fixture.selectedServer=p.id;break
      case "diagnostics.check": result={items:[{name:"Configuration (fixture)",status:"info",message:"Not configured yet: add a subscription or a server"},{name:"Runtime (fixture)",status:"ok",message:"Fixture: check passed"}]};break
      case "diagnostics.export": result={path:"/tmp/vpnrouter-fixture/very-long-directory-for-export-feedback/diagnostics-2026-10-23-fixture.zip"};break
      default: throw new Error("Unexpected mock request: "+method)
    }
    backend.feedChunk(JSON.stringify(error ? {v:1,id:request.id,error:error} : {v:1,id:request.id,result:result})+"\n")
  }
  function respond(line) {
    var request=JSON.parse(line)
    fixture.messages.push(request.method)
    fixture.lastParams=request.params
    if (request.method==="cancel") fixture.lastCancelId=request.params.id
    if (fixture.holdMethod===request.method) { fixture.held=request;return }
    var fail=fixture.failNext===request.method
    if(fail) fixture.failNext=""
    Qt.callLater(function(){fixture.complete(request,fail)})
  }
  function release(error,nextHold) { var request=fixture.held;fixture.held=null;fixture.holdMethod=nextHold || "";fixture.complete(request,error) }
  Vpn.Service { id: backend; processDisabled:true;fakeBackend:fixture.respond }
  Vpn.BarWidget { id: barStateProbe; service: backend; settings: ({locale: fixture.locale}); visible: false }
  Vpn.Panel { id: consumer;objectName:"consumer";width:parent.width;height:parent.height;mode:"advanced";service:backend }
  Component { id: lazyPanelFactory; Vpn.Panel { service:backend; mode:"simple"; width:440; height:764 } }
  Timer {
    interval:80;running:true
    onTriggered: {
      Commons.Style.reduceMotion=fixture.reducedMotion
      consumer.mode="advanced"
      backend.setLocale(fixture.locale);consumer.currentTab=fixture.tab;consumer.open();backend.getApps()
      if (fixture.stateName === "unavailable") {backend.backendMissing=true;backend.capabilities={connect:false}}
      if (fixture.stateName === "error") backend.lastError=backend.tr("error.timeout")
      if (fixture.stateName === "connecting") {backend.activeOperation="connect";backend.busy=true}
      var apps=fixture.find(consumer,function(x){return x.objectName==="vpnAppsView"});if(apps) apps.windowToplevels=[]
    }
  }
  Timer {
    interval:fixture.captureDelay;running:true
    onTriggered: {
      try {
        // Exercise the actual host TOML loaders; never inject a hand-written palette.
        checks.tryVerify(function() { return Commons.Color.colorsFile.loaded }, 2000, "Host palette startup loaded")
        checks.tryVerify(function() { return Commons.Color.shellFile.loaded }, 2000, "Host shell tokens loaded")
        checks.wait(30)
        if(fixture.suite) checks.run()
        checks.prepareCapture()
        checks.wait(fixture.settleDelay)
        if (fixture.stateName === "error") {backend.lastError=backend.tr("error.timeout");checks.wait(20)}
        checks.equal(String(VpnUi.Brand.background), String(Commons.Color.popups.background), "Mascot uses popup luminance")
        console.log("QML_READY",JSON.stringify({suite:fixture.suite,capture:fixture.capture,requests:fixture.messages,geometry:checks.geometry(),theme:fixture.theme,dark:VpnUi.Brand.dark,font:Commons.Style.font.family,background:String(Commons.Color.background),accent:String(Commons.Color.accent),urgent:String(Commons.Color.urgent),muted:String(Commons.Color.muted),popup:String(Commons.Color.popups.background),tokens:Commons.Color.shellValues,arc:fixture.find(consumer,function(x){return x.objectName==="vpnConnectingArc"}).rotation}))
      } catch(e) { console.error("QML_FAIL",fixture.suite,String(e),e.stack) }
      fixture.previewReady=true
    }
  }
  TestCase {
    id: checks
    name:"VPNRouterInteractions"
    when:false
    function expect(condition,message) {if(!condition) throw new Error(message || "Expectation failed")}
    function equal(actual,expected,message) {if(actual!==expected) throw new Error((message || "Mismatch")+": expected "+JSON.stringify(expected)+", observed "+JSON.stringify(actual))}
    function byName(name) { var x=fixture.find(consumer,function(x){return x.objectName===name && x.visible});expect(x!==null,name);return x }
    function page(name) {return byName("vpn"+name+"View")}
    function button(parent,key) {
      var text=backend.tr(key)
      var x=fixture.find(parent,function(x){return x.visible && x.enabled && x.clicked!==undefined && typeof x.text==="string" && (x.text===text || x.text.endsWith(" "+text))})
      expect(x!==null,"Button "+key);return x
    }
    function field(parent,placeholder) {var x=fixture.find(parent,function(x){return x.placeholderText===backend.tr(placeholder) && x.isPassword!==undefined});expect(x!==null,placeholder);return x}
    function go(tab) {consumer.openSection(tab);byName("vpnContentViewport").contentY=0;wait(35)}
    function focusInput(item) {if(typeof item.focusInput==="function") item.focusInput();else item.forceActiveFocus()}
    function activate(item,key) {focusInput(item);wait(5);keyClick(key || Qt.Key_Return);wait(45)}
    function click(item) {item.forceActiveFocus();wait(5);mouseClick(item);wait(45)}
    function fill(item,text) {item.text=text;focusInput(item);wait(5)}
    function count(method) {return fixture.messages.filter(function(m){return m===method}).length}
    function geometry() {
      var frame=fixture.find(consumer,function(x){return x.contentWidth!==undefined && x.availableHeight!==undefined})
      var nav=fixture.find(consumer,function(x){return x.objectName==="vpnSectionHeader"})
      return [frame.x,frame.y,frame.width,frame.height,nav.x,nav.y]
    }
    function visibleNotice(key,args) {
      var ink=fixture.find(consumer,function(x){return x.visible && x.objectName==="vpnNoticeText"})
      if(ink) equal(String(ink.color),String(Commons.Color.popups.text),"Notice body uses popup text, including errors")
      var text=backend.tr(key,args)
      var notice=fixture.find(consumer,function(x){return x.visible && x.objectName==="vpnNoticeText" && x.text===text})
      expect(notice!==null,"Visible notice "+key)
      var view=byName("vpnContentViewport"),point=notice.mapToItem(view,0,0)
      expect(point.y>=-1 && point.y+notice.height<=view.height+1,"Feedback is inside visible viewport: "+key+" y="+point.y)
    }
    function handledFailure(p,key,args) {
      expect(!p.pending,"Rejected form is no longer pending")
      equal(backend.activeOperation,"","Rejected request releases controls")
      equal(backend.lastError,"","Handled error has no duplicate global notice")
      var notices=fixture.all(consumer,function(x){return x.visible && x.objectName==="vpnNoticeText" && x.text.length>0},[])
      equal(notices.length,1,"Handled error has one visible notice")
      visibleNotice(key,args)
    }
    function subscriptions() {
      go("subscriptions");var p=page("Subscriptions")
      click(button(p,"subscriptions.addTitle"));expect(p.showAddForm)
      var name=field(p,"subscriptions.namePlaceholder"),url=field(p,"subscriptions.urlPlaceholder")
      url.focusInput();keyClick(Qt.Key_Tab);wait(5);keyClick(Qt.Key_Tab);wait(5);expect(name.activeFocus,"Tab URL → eye → optional name")
      var before=count("subscriptions.add");activate(name);equal(count("subscriptions.add"),before);visibleNotice("subscriptions.missingUrl")
      fill(name,"Fixture subscription");fill(url,"not-a-url");activate(name);equal(count("subscriptions.add"),before);visibleNotice("subscriptions.urlScheme");expect(p.showAddForm)
      for (var pair of [["https://","subscriptions.invalidUrl"],["https://bad host/private","subscriptions.urlSpace"],
                        ["https://example.invalid/"+"x".repeat(2048),"subscriptions.urlLong"]]) {
        fill(url,pair[0]);activate(name);equal(count("subscriptions.add"),before);visibleNotice(pair[1])
        equal(url.echoMode,TextInput.Password);equal(url.text,pair[0])
      }
      fill(url,"not-a-url")
      equal(url.echoMode,TextInput.Password);url.forceActiveFocus();keyClick(Qt.Key_Tab);wait(5);keyClick(Qt.Key_Space);wait(5);equal(url.echoMode,TextInput.Normal,"Eye keyboard reveals")
      keyClick(Qt.Key_Return);wait(5);equal(url.echoMode,TextInput.Password)
      click(button(p,"action.cancel"));expect(!p.showAddForm);equal(url.text,"");equal(name.text,"");expect(!url.showPassword)
      click(button(p,"subscriptions.addTitle"));fill(name,"Fixture subscription");fill(url,"https://example.invalid/sub")
      fixture.holdMethod="subscriptions.add";activate(name);expect(p.pending);expect(p.showAddForm);equal(url.text,"https://example.invalid/sub");visibleNotice("operation.pending")
      activate(name);equal(count("subscriptions.add"),before+1,"Pending cannot duplicate")
      fixture.release(true);wait(35);expect(!p.pending);expect(p.showAddForm);handledFailure(p,"subscriptions.addFailed");equal(url.text,"https://example.invalid/sub")
      activate(name);expect(!p.showAddForm);equal(url.text,"");equal(name.text,"");visibleNotice("subscriptions.added")
      backend.listServers();tryVerify(function(){return backend.serversLoaded},2000,"Server fixture loaded")
      var keptServers=JSON.stringify(backend.servers)
      fixture.holdMethod="subscriptions.refresh";activate(button(p,"subscriptions.refreshAll"))
      var refreshRequest=fixture.held;fixture.held=null;fixture.holdMethod=""
      backend.feedChunk(JSON.stringify({v:1,id:refreshRequest.id,error:{code:"subscription_refresh_failed",message:"Fixture backend failure"}})+"\n")
      wait(25);visibleNotice("subscriptions.refreshFailed")
      equal(JSON.stringify(backend.servers),keptServers,"Refresh failure keeps the displayed servers")
      backend.setLocale(fixture.locale==="ru"?"en":"ru");wait(15);visibleNotice("subscriptions.refreshFailed")
      backend.setLocale(fixture.locale);backend.clearLastError()
      console.log("QML_PASS subscriptions empty invalid-url masking cancel pending failure-retention retry-success typed-refresh-error locale-change")
    }
    function serversImport() {
      go("servers");var p=page("Servers");click(button(p,"action.import"));expect(p.showImportBox)
      var area=byName("vpnServerImport"),before=count("servers.import")
      area.forceActiveFocus();keyClick(Qt.Key_Return,Qt.ControlModifier);wait(25);equal(count("servers.import"),before);visibleNotice("form.required")
      fill(area,"vless://fixture@example.invalid:443#Fixture\ninvalid server")
      keyClick(Qt.Key_Return,Qt.ControlModifier);wait(35)
      equal(p.invalidLine,2,"A mixed paste identifies the non-link row")
      equal(count("servers.import"),before,"A malformed paste cannot be partially submitted")
      fill(area,"invalid server");fixture.holdMethod="servers.import";keyClick(Qt.Key_Return,Qt.ControlModifier);wait(20);expect(p.pending);fixture.release(true);wait(45)
      expect(p.showImportBox);equal(area.text,"invalid server");handledFailure(p,"servers.invalidImport")
      fill(area,"vless://fixture@example.invalid:443#Fixture");fixture.holdMethod="servers.import";keyClick(Qt.Key_Return,Qt.ControlModifier);wait(20);expect(p.pending);visibleNotice("operation.pending")
      fixture.release(false);wait(45);expect(!p.showImportBox);equal(area.text,"");visibleNotice("servers.imported")
      click(button(p,"action.import"));fill(area,"discard me");click(button(p,"action.cancel"));expect(!p.showImportBox);equal(area.text,"")
      console.log("QML_PASS servers empty rejected-text retained pending imported cancel")
    }
    function homeAutoConnect() {
      consumer.setDisplayMode("simple");wait(60)
      var manual=byName("vpnConnect"),hero=byName("vpnHero")
      expect(!fixture.find(hero,function(x){return x.visible && x.objectName==="vpnHomeAutoConnect"}),"Old service hides verified connect")
      fixture.serverAutoConnectAvailable=true;backend.refreshSnapshot();wait(50)
      var automatic=byName("vpnHomeAutoConnect")
      equal(automatic.text,backend.tr("servers.autoSelect"))
      equal(manual.text,backend.tr("action.connect"))
      expect(manual.enabled && automatic.enabled,"Both connection actions available")
      expect(automatic.width>=automatic.implicitWidth && manual.width>=manual.implicitWidth,"No clipped action labels")
      expect(automatic.x>=manual.x+manual.width && automatic.y===manual.y,"Primary actions share the same row")
      fixture.holdMethod="servers.autoConnect";click(automatic)
      expect(!manual.enabled && !automatic.enabled && hero.busy,"Double clicks cannot start a second action")
      equal(byName("vpnStateTitle").text,backend.tr("home.checkingServers"))
      equal(fixture.held.params.revision,"fixture")
      var pending=fixture.held.id
      click(byName("vpnCancelOperation"))
      equal(fixture.lastCancelId,pending)
      equal(count("disconnect"),0)
      equal(count("connect"),0)
      expect(automatic.enabled,"Cancelled action can be retried")
      fixture.holdMethod="servers.autoConnect";activate(automatic,Qt.Key_Space)
      fixture.release({code:"no_verified_server",message:"Fixture"});wait(60)
      equal(byName("vpnStateDetail").text,backend.tr("servers.noVerifiedServer"))
      equal(fixture.selectedServer,"manual")
      fixture.holdMethod="servers.autoConnect";click(automatic)
      consumer.close();wait(35)
      backend.handleEvent("state",Object.assign({},fixture.snapshot(),{state:"connecting",busy:true}))
      fixture.release(false);wait(35);consumer.open();wait(85)
      equal(count("connect"),0,"Home never sends a second connect")
      equal(byName("vpnStateTitle").text,backend.tr("state.connected"))
      equal(byName("vpnHomeServerName").text,fixture.servers[1].name)
      equal(manual.text,backend.tr("action.disconnect"))
      expect(automatic.enabled && manual.enabled && barStateProbe.isConnected,"Reopen retains the verified route")
      expect(barStateProbe.barTooltip.indexOf(backend.tr("bar.toggle",[backend.tr("action.disconnect").toLowerCase()]))!==-1,"Tooltip explains the actual right-button action")
      fixture.holdMethod="servers.autoConnect";click(automatic)
      fixture.release({code:"no_verified_server",message:"Fixture"});wait(60)
      equal(byName("vpnStateDetail").text,backend.tr("home.noSwitch"))
      expect(barStateProbe.isConnected && manual.enabled,"Failed recheck retains the running tunnel")
      backend.handleEvent("state",Object.assign({},fixture.snapshot(),{state:"error",errorCode:"connection_lost",capabilities:{disconnect:true,connect:false}}));wait(30)
      equal(byName("vpnStateTitle").text,backend.tr("home.unconfirmed"))
      equal(manual.text,backend.tr("action.disconnect"))
      expect(manual.enabled && !barStateProbe.isConnected,"An unconfirmed owned process remains stoppable")
      equal(barStateProbe.visualState,"connecting","The bar shows recovery until the child is verified")
      backend.handleEvent("state",Object.assign({},fixture.snapshot(),{state:"error",errorCode:"stop_failed",capabilities:{disconnect:true,connect:false}}));wait(30)
      equal(barStateProbe.visualState,"error","A genuine stop failure is still an error")
      backend.handleEvent("state",fixture.snapshot());wait(30)
      expect(barStateProbe.isConnected,"Recovered service restores the bar")
      fixture.holdMethod="disconnect";click(manual);equal(count("disconnect"),1)
      fixture.stateName="disconnected"
      backend.handleEvent("state",fixture.snapshot());wait(25)
      expect(!manual.enabled && !automatic.enabled,"No inert buttons while Disconnect awaits acknowledgement")
      fixture.release(false);wait(35)
      expect(manual.enabled && automatic.enabled,"The first enabled click must work after Disconnect")
      click(automatic);expect(barStateProbe.isConnected,"One click reconnects after the disconnect reply")
      click(manual);equal(count("disconnect"),2)
      click(manual);equal(count("connect"),1)
      expect(barStateProbe.isConnected && !hero.busy,"Manual connection works after verification")
      equal(byName("vpnStateDetail").text,backend.tr("home.active"),"A past check cannot shadow a later connection")
      console.log("QML_PASS homeAutoConnect layout manual cancel no-route reattach retained-tunnel recovery")
    }
    function serverAutoSelect() {
      go("servers")
      var p=page("Servers")
      expect(!fixture.find(p,function(x){return x.visible && x.objectName==="vpnServerAutoSelect"}),"Old snapshot hides Auto-select")
      fixture.serverAutoSelectAvailable=true;backend.refreshSnapshot();wait(30)
      var action=byName("vpnServerAutoSelect")
      expect(byName("vpnServerRow-manual").current)
      fixture.holdMethod="servers.autoSelect";click(action)
      equal(fixture.lastParams.revision,"fixture")
      equal(action.text,backend.tr("servers.autoSelecting"));expect(action.busy && !action.enabled)
      fixture.release({code:"no_verified_server",message:"Fixture failure"});wait(45)
      visibleNotice("servers.noVerifiedServer")
      expect(byName("vpnServerRow-manual").current && !byName("vpnServerRow-sub").current)
      expect(action.enabled,"Auto-select can be retried")

      fixture.holdMethod="servers.autoSelect";activate(action)
      var requestId=fixture.held.id
      backend.state="connecting"
      click(byName("vpnCancelServerAutoSelect"))
      equal(fixture.lastParams.id,requestId)
      equal(count("disconnect"),0,"Cancel addresses the selection request during a connection transition")
      backend.state="disconnected"
      visibleNotice("error.cancelled")
      expect(byName("vpnServerRow-manual").current)

      var search=fixture.find(p,function(x){return x.placeholderText===backend.tr("servers.searchPlaceholder")})
      fill(search,"Frankfurt")
      click(action)
      equal(search.text,"","A successful choice is visible even after a search")
      expect(!byName("vpnServerRow-manual").current && byName("vpnServerRow-sub").current)
      equal(backend.activeServer,fixture.servers[1].name)
      activate(byName("vpnServerRow-manual"),Qt.Key_Space)
      expect(byName("vpnServerRow-manual").current,"Manual choice remains available")
      equal(p.noticeKey,"","A manual choice clears the previous verified result")
      console.log("QML_PASS serverAutoSelect old-snapshot pending failure-retention cancel refreshed-selection manual-selection")
    }
    function customImport() {
      go("custom");var p=page("CustomConfig");click(button(p,"custom.addTitle"));expect(p.showImportForm)
      var name=field(p,"custom.nameLabel"),area=byName("vpnCustomJson"),before=count("custom.import")
      area.forceActiveFocus();keyClick(Qt.Key_Return,Qt.ControlModifier);wait(20);visibleNotice("form.required");equal(count("custom.import"),before)
      fill(name,"Fixture config");fill(area,"{");keyClick(Qt.Key_Return,Qt.ControlModifier);wait(20);visibleNotice("custom.invalidJson");equal(count("custom.import"),before)
      expect(p.issueLine===1 && area.activeFocus,"Open brace pinpoints the line without exposing JSON")
      fill(area,"[]");keyClick(Qt.Key_Return,Qt.ControlModifier);wait(20);visibleNotice("custom.invalidJson");equal(count("custom.import"),before)
      fill(area,'{"outbounds":[]}');fixture.holdMethod="custom.import";keyClick(Qt.Key_Return,Qt.ControlModifier);wait(20);expect(p.pending);fixture.release(true);wait(45);handledFailure(p,"custom.invalidConfig");expect(p.showImportForm);equal(area.text,'{"outbounds":[]}')
      fixture.holdMethod="custom.import";area.forceActiveFocus();keyClick(Qt.Key_Return,Qt.ControlModifier);wait(20);expect(p.pending)
      fixture.release(false);wait(45);expect(!p.showImportForm);equal(area.text,"");equal(name.text,"");visibleNotice("custom.imported")
      click(button(p,"custom.addTitle"));fill(name,"Discard");fill(area,"{}");click(button(p,"action.cancel"));equal(area.text,"");equal(name.text,"")
      click(button(p,"custom.addTitle"));fill(name,fixture.configs[0].name.toUpperCase());fill(area,"{}")
      var writes=count("custom.import")
      activate(button(p,"action.import"));equal(count("custom.import"),writes)
      equal(reviewPart("Name").text,fixture.configs[0].name,"Case-only changes still require replacement review")
      area.text='{"changed":true}';wait(20)
      expect(!reviewPart("Confirm").enabled,"Changed JSON invalidates the previous review")
      activate(reviewPart("Cancel"));equal(area.text,'{"changed":true}')
      activate(button(p,"action.import"));activate(reviewPart("Confirm"));wait(45)
      equal(count("custom.import"),writes+1,"One confirmed replacement")
      expect(!p.showImportForm && !area.text,"The confirmed save clears the secret editor")
      console.log("QML_PASS custom required malformed-json array backend-rejection pending retry-success cancel")
    }
    function rules() {
      go("rules");var p=page("Rules"),area=byName("vpnRulesEditor")
      fill(area,"invalid rule");fixture.holdMethod="rules.set";keyClick(Qt.Key_Return,Qt.ControlModifier);wait(20);expect(p.pending);fixture.release(true);wait(45);handledFailure(p,"rules.fields",[1]);equal(area.text,"invalid rule")
      var issue=byName("vpnRuleIssue")
      expect(issue.mapToItem(area,0,0).y>=area.height,"A rejected rule is explained below its editor")
      fill(area,"# note\n! proxy domain example.org\nwrong domain sample.invalid")
      fixture.failNext="rules.set";activate(button(p,"rules.saveBtn"));handledFailure(p,"rules.action",[3])
      fill(area,"invalid rule")
      go("profiles");go("rules")
      equal(area.text,"invalid rule","A rejected draft survives navigation")
      var saved=fixture.rulesText
      fixture.rulesText="DOMAIN,external.invalid,proxy";backend.getRules();wait(35)
      equal(area.text,"invalid rule","An external change keeps the draft intact")
      var writes=count("rules.set");p.save();p.importText();equal(count("rules.set"),writes)
      expect(p.changedElsewhere && !p.canWrite,"Cannot apply a stale draft")
      fill(area,saved)
      expect(!p.dirty && p.changedElsewhere && !p.canWrite,"Undo cannot save a now stale original")
      p.save();equal(count("rules.set"),writes)
      activate(button(p,"settings.discardDraft"));equal(area.text,fixture.rulesText)
      fixture.rulesText=saved;backend.getRules();wait(35);equal(area.text,saved)
      fill(area,"DOMAIN,edited.invalid,proxy");var priority=byName("vpnRulesPriority");priority.forceActiveFocus();keyClick(Qt.Key_Right);keyClick(Qt.Key_Space);wait(5);equal(p.selectedPriority,"custom_first")
      activate(button(p,"rules.saveBtn"));wait(35);equal(fixture.rulesText,"DOMAIN,edited.invalid,proxy");visibleNotice("rules.saved")
      fill(area,"");activate(button(p,"rules.importBtn"));visibleNotice("form.required")
      fill(area,"bad-json");fixture.failNext="rules.import";activate(button(p,"rules.importBtn"));handledFailure(p,"rules.invalidImport");equal(area.text,"bad-json")
      fill(area,'{"rules":[]}');activate(button(p,"rules.importBtn"));wait(25);visibleNotice("rules.importedSuccess");equal(area.text,"DOMAIN,imported.invalid,proxy")
      fill(area,"UNSAVED DRAFT");var format=byName("vpnRulesFormat");format.forceActiveFocus();keyClick(Qt.Key_Right);keyClick(Qt.Key_Return);equal(p.importExportFormat,"csv")
      fixture.holdMethod="rules.export";activate(button(p,"rules.exportBtn"));expect(p.pending);fixture.release(false);wait(25)
      equal(area.text,"UNSAVED DRAFT","Export preserves draft");equal(byName("vpnRulesExport").text,"domain,example.invalid,proxy");equal(p.statusNotice,"rules.exportReady")
      fixture.failNext="rules.export";activate(button(p,"rules.exportBtn"));expect(p.noticeError);equal(p.exportedText,"")
      activate(button(p,"rules.exportBtn"));expect(p.exportedText!=="");equal(p.noticeArgs[0],"CSV")
      fill(area,"DOMAIN,new.invalid,proxy")
      fixture.holdMethod="rules.get";activate(button(p,"rules.saveBtn"))
      expect(p.pending && !p.canWrite,"Save waits for a new snapshot")
      fixture.release(true);wait(35)
      equal(p.statusNotice,"rules.readbackFailed","An accepted write with failed readback has its own outcome")
      expect(!p.canWrite);equal(area.text,"DOMAIN,new.invalid,proxy")
      activate(button(p,"action.refresh"));wait(45)
      expect(p.loaded,"Retry reads the current rules")
      console.log("QML_PASS rules edit invalid priority save import-empty import-error import-success format export-preserves-draft no-fake-file retry")
    }
    function settings() {
      go("settings")
      var unsupported=fixture.all(page("Settings"),function(x){return x.objectName==="vpnUnsupportedSettings" && x.text===backend.tr("settings.unsupported")},[])
      expect(unsupported.length>0,"Unsupported explanation is present")
      for (var description of unsupported) {
        var item=description
        while (item && item!==page("Settings")) {equal(item.opacity,1,"Unsupported explanations keep full opacity");item=item.parent}
      }
      go("settings");var p=page("Settings"),mtu=fixture.find(p,function(x){return x.placeholderText==="1420"}),cidr=byName("vpnSettingsCidrs")
      fill(mtu,"");keyClick(Qt.Key_1);keyClick(Qt.Key_4);keyClick(Qt.Key_0);keyClick(Qt.Key_0);equal(mtu.text,"1400","MTU typing is not clamped per keystroke")
      fill(mtu,"abc");activate(mtu);visibleNotice("settings.invalidMtu");equal(fixture.savedSettings.mtu,1420)
      expect(mtu.activeFocus,"An invalid MTU keeps editing focus")
      go("profiles");go("settings")
      equal(mtu.text,"abc","A refresh must not erase a partially typed packet size")
      expect(p.dirty && !p.changedElsewhere,"Unchanged settings preserve the draft")
      fixture.savedSettings=Object.assign({},fixture.savedSettings,{mtu:1450})
      backend.getSettings();wait(50)
      equal(mtu.text,"abc","External updates do not destroy the draft")
      expect(p.changedElsewhere && !byName("vpnSettingsSave").enabled,"Cannot overwrite a changed settings snapshot")
      var writes=count("settings.set");p.submit();equal(count("settings.set"),writes)
      fill(mtu,"1420")
      expect(!p.dirty && p.changedElsewhere && !p.canWrite,"Undo cannot reapply a stale packet size")
      p.submit();equal(count("settings.set"),writes)
      activate(button(byName("vpnSettingsActions"),"settings.discardDraft"));equal(mtu.text,"1450")
      fixture.savedSettings=Object.assign({},fixture.savedSettings,{mtu:1420})
      backend.getSettings();wait(50);equal(mtu.text,"1420")
      fill(mtu,"1400");fill(cidr,"bad subnet");fixture.holdMethod="settings.set";keyClick(Qt.Key_Return,Qt.ControlModifier);wait(20);expect(p.pending);fixture.release(true);wait(45);handledFailure(p,"settings.invalid");equal(cidr.text,"bad subnet");equal(fixture.lastParams.values.routeExcludeAddress[0],"bad subnet","No silently discarded CIDR")
      var toggles=fixture.all(p,function(x){return x.toggled!==undefined && x.label!==undefined},[])
      var editable=toggles.filter(function(x){return x.enabled})
      for(var i=editable.length-1;i>=0;i--) activate(editable[i],Qt.Key_Space)
      expect(!toggles.some(function(x){return x.visible && (x.label===backend.tr("settings.killSwitch") || x.label===backend.tr("settings.dnsLeak"))}),"Unsupported switches are not presented as choices")
      activate(button(byName("vpnSettingsActions"),"settings.revert"));equal(mtu.text,"1420");equal(cidr.text,"192.168.0.0/16");expect(!p.ipv6Val && !p.strictDnsVal)
      expect(editable[0].checked===false,"Toggle binding survives edit/revert")
      visibleNotice("settings.reverted")
      fill(mtu,"1400");fill(cidr,"10.0.0.0/8\n2001:db8::/32");activate(editable[0],Qt.Key_Space)
      fixture.holdMethod="settings.set";activate(button(byName("vpnSettingsActions"),"settings.save"));expect(p.pending);fixture.release(false);wait(45)
      equal(fixture.savedSettings.mtu,1400);expect(fixture.savedSettings.ipv6Enabled);equal(fixture.savedSettings.routeExcludeAddress.length,2);equal(cidr.text,"10.0.0.0/8\n2001:db8::/32");visibleNotice("settings.saved")
      activate(editable[0],Qt.Key_Space);expect(!p.ipv6Val);activate(button(byName("vpnSettingsActions"),"settings.revert"));expect(p.ipv6Val && editable[0].checked,"Revert uses newly saved values")
      var strict=byName("vpnSuperStrictToggle")
      activate(strict,Qt.Key_Space);expect(strict.checked);expect(!fixture.savedSettings.superStrictMode)
      activate(button(byName("vpnSettingsActions"),"settings.save"));wait(45);expect(fixture.savedSettings.superStrictMode)
      expect(strict.description.indexOf(backend.tr("settings.superStrictBlocked"))>=0)
      expect(!cidr.enabled)
      expect(backend.superStrictMode)
      equal(backend.superStrictState,"network_blocked")
      activate(strict,Qt.Key_Space);activate(button(byName("vpnSettingsActions"),"settings.save"));wait(45)
      equal(fixture.savedSettings.superStrictMode,false);equal(fixture.savedSettings.routeExcludeAddress.length,2)
      // A previously saved enabled value is not known until the next read completes.
      fixture.savedSettings=Object.assign({},fixture.savedSettings,{strictDns:true})
      fixture.holdMethod="settings.get"
      var before=count("settings.set")
      go("settings")
      var save=byName("vpnSettingsSave")
      expect(!save.enabled && p.reading,"Editing waits for the new settings")
      p.submit();equal(count("settings.set"),before,"Early submission must be inert")
      fixture.release(false);wait(45)
      var dns=byName("vpnStrictDnsToggle")
      expect(dns.checked && dns.enabled && save.enabled)
      fill(mtu,"1390");fixture.holdMethod="settings.set";activate(save)
      expect(!("strictDns" in fixture.lastParams.values),"MTU changes do not touch strict DNS")
      fixture.release(false);wait(45)
      expect(fixture.savedSettings.strictDns && dns.checked)
      activate(dns,Qt.Key_Space);expect(!dns.checked)
      fixture.failNext="settings.set";activate(save);handledFailure(p,"settings.invalid")
      expect(fixture.savedSettings.strictDns && !dns.checked,"Rejected write keeps the explicit draft")
      fixture.holdMethod="settings.get";activate(save)
      expect(p.pending && !save.enabled,"Wait for settings readback before claiming success")
      fixture.release(false);wait(45)
      equal(fixture.savedSettings.strictDns,false);visibleNotice("settings.saved")
      activate(dns,Qt.Key_Space);activate(save);expect(fixture.savedSettings.strictDns && dns.checked)
      fixture.failNext="settings.get";go("settings")
      expect(!save.enabled && !p.reading,"Failed refresh invalidates the previous settings")
      activate(button(byName("vpnSettingsActions"),"action.refresh"));expect(save.enabled && dns.checked,"Successful retry restores editing")
      console.log("QML_PASS settings real-typing invalid-mtu cidr-no-loss backend-rejection all-editable-toggles revert bindings pending saved ipv6-cidr")
    }
    function routing() {
      go("apps")
      var savedEditor=byName("vpnAppListEditor")
      var choice=byName("vpnRoutingChoice");activate(choice)
      keyClick(Qt.Key_Right);keyClick(Qt.Key_Return);wait(35);equal(backend.routingMode,"full")
      expect(!savedEditor.visible,"Full tunnel cannot look like an editable exception list")
      equal(byName("vpnRoutingConsequence").text,backend.tr("apps.fullExplanation"))
      keyClick(Qt.Key_Left);keyClick(Qt.Key_Space);wait(35);equal(backend.routingMode,"split")
      expect(savedEditor.visible && byName("vpnRoutingConsequence").text===backend.tr("apps.otherInclude"))
      choice=byName("vpnAppRuleChoice");choice.forceActiveFocus();keyClick(Qt.Key_Right);keyClick(Qt.Key_Return);wait(35);equal(backend.routingAppsMode,"exclude")
      keyClick(Qt.Key_Left);keyClick(Qt.Key_Space);wait(35);equal(backend.routingAppsMode,"include")
      consumer.setDisplayMode("simple");wait(40)
      var ordinaryChoice=byName("vpnHomeRoutingChoice")
      backend.applySnapshot(Object.assign({},fixture.snapshot(),{superStrictMode:true}));wait(20)
      equal(byName("vpnStateTitle").text,backend.tr("settings.superStrict"))
      equal(byName("vpnRoutingSummary").text,backend.tr("settings.superStrictHint"))
      expect(!ordinaryChoice.visible)
      backend.applySnapshot(fixture.snapshot());wait(20)
      choice=byName("vpnHomeRoutingChoice");choice.forceActiveFocus();keyClick(Qt.Key_Right);keyClick(Qt.Key_Return);wait(35);equal(backend.routingMode,"full")
      expect(fixture.find(byName("vpnHomeRoutingChoice"),function(x){return x.objectName==="vpnChoice-full"}).selected,"Full pill selected")
      equal(byName("vpnRoutingSummary").text,backend.tr("home.allTraffic"))
      keyClick(Qt.Key_Left);keyClick(Qt.Key_Space);wait(35);equal(backend.routingMode,"split")
      click(fixture.find(byName("vpnHomeRoutingChoice"),function(x){return x.objectName==="vpnChoice-full"}));equal(backend.routingMode,"full");click(fixture.find(byName("vpnHomeRoutingChoice"),function(x){return x.objectName==="vpnChoice-split"}));equal(backend.routingMode,"split")
      var before=fixture.messages.length
      fixture.holdMethod="routing.set";click(fixture.find(byName("vpnHomeRoutingChoice"),function(x){return x.objectName==="vpnChoice-full"}));expect(!choice.enabled,"Pending disables group")
      fixture.release(true);wait(35);equal(backend.routingMode,"split","Rejected change retains confirmed value")
      equal(byName("vpnRoutingSummary").text,backend.tr("home.routeFailed"),"Rejection is next to the routing choice")
      fixture.holdMethod="routing.set";click(fixture.find(byName("vpnHomeRoutingChoice"),function(x){return x.objectName==="vpnChoice-full"}));fixture.release(false);wait(35);equal(backend.routingMode,"full")
      consumer.openSection("apps");wait(35)
      console.log("QML_PASS routing apps-home arrows-return-space-pointer pending-failure-success")
    }

    function appsDiscovery() {
      go("apps")
      var apps=page("Apps"),initial=JSON.stringify(geometry())
      equal(apps.runningApps.length,7);equal(apps.otherProcesses.length,5)
      expect(!apps.otherProcessesExpanded)
      expect(fixture.find(apps,function(x){return x.objectName==="vpnAppIcon-codex"})===null,"Collapsed processes have no row")
      var disclosure=byName("vpnOtherProcessesToggle"),lastApp=byName("vpnAppRow-thunderbird")
      expect(disclosure.y>=lastApp.y+lastApp.height,"Disclosure follows the last app without overlap")
      activate(disclosure);expect(apps.otherProcessesExpanded,"Return expands processes")
      expect(byName("vpnAppIcon-codex")!==null)
      activate(disclosure,Qt.Key_Space);expect(!apps.otherProcessesExpanded,"Space collapses processes")
      click(disclosure);expect(apps.otherProcessesExpanded,"Pointer expands processes")
      click(disclosure);expect(!apps.otherProcessesExpanded,"Pointer collapses processes")
      var search=field(apps,"apps.searchPlaceholder")
      focusInput(search)
      for(var key of [Qt.Key_C,Qt.Key_O,Qt.Key_D,Qt.Key_E,Qt.Key_X]) keyClick(key)
      wait(30);equal(apps.runningApps.length,0);equal(apps.otherProcesses.length,1)
      expect(apps.otherProcessesExpanded,"Search reveals a collapsed process")
      var add=fixture.find(byName("vpnAppRow-codex"),function(x){return x.selected===false && x.clicked!==undefined})
      expect(add!==null);activate(add)
      expect(backend.apps.include.indexOf("codex")!==-1,"Search result can be selected")
      var remove=fixture.find(apps,function(x){return x.tooltipText===backend.tr("apps.removeApp",["codex"])})
      activate(remove,Qt.Key_Space);expect(backend.apps.include.indexOf("codex")===-1)
      var clear=fixture.find(search,function(x){return x.objectName==="vpnClearSearch"})
      expect(clear && clear.visible);activate(clear);wait(30)
      expect(!apps.otherProcessesExpanded && search.activeFocus && !search.text,"Clear restores the whole process list and input focus")
      for(var windows of [[{lastIpcObject:{class:"CODEX"}}],[{wayland:{appId:"codex"}}]]) {
        apps.windowToplevels=windows;wait(30)
        equal(apps.runningApps.length,8,"Opening window promotes process")
        equal(apps.otherProcesses.length,4)
        expect(apps.runningApps.some(function(app){return app.name==="codex" && app.hasWindow}),"Window matching preserves the process key")
        apps.windowToplevels=[];wait(30)
        equal(apps.runningApps.length,7,"Closing window demotes process")
        equal(apps.otherProcesses.length,5)
      }
      var manual=field(apps,"apps.customAppPlaceholder")
      for(var pointer of [false,true]) {
        fill(manual,"CustomCaseApp");fixture.holdMethod="apps.set"
        if(pointer) click(button(apps,"apps.addApp"));else activate(manual)
        expect(apps.pending && !manual.enabled,"Pending manual name is disabled")
        equal(manual.text,"CustomCaseApp","Pending name is retained")
        fixture.release(true);wait(35)
        expect(!apps.pending && manual.enabled,"Rejected manual entry re-enables")
        equal(manual.text,"CustomCaseApp","Wire rejection retains the exact process name")
        expect(backend.apps.include.indexOf("CustomCaseApp")===-1)
        visibleNotice("form.failed");backend.clearLastError();wait(15)
        if(pointer) click(button(apps,"apps.addApp"));else activate(manual)
        equal(manual.text,"","Successful retry clears the field")
        expect(backend.apps.include.indexOf("CustomCaseApp")!==-1,"Exact-case manual name is stored")
        click(fixture.find(apps,function(x){return x.tooltipText===backend.tr("apps.removeApp",["CustomCaseApp"])}))
      }
      fill(manual,"RetryMe")
      fixture.failNext="apps.list";backend.getApps();wait(35)
      expect(!manual.visible && byName("vpnReloadApps").visible,"A failed refresh blocks stale edits")
      var writes=count("apps.set")
      apps.addApp("Other");equal(count("apps.set"),writes,"No change against a failed list")
      activate(byName("vpnReloadApps"));wait(35)
      expect(byName("vpnAppListEditor").visible && manual.enabled,"Reload unblocks the editor")
      equal(manual.text,"RetryMe","Retry keeps the typed process name")
      equal(JSON.stringify(geometry()),initial,"Disclosure/search/window updates keep panel geometry")
      console.log("QML_PASS appsDiscovery disclosure-return-space-pointer search-add-remove live-window-class-wayland-refresh manual-wire-rejection-retry-keyboard-pointer stable-geometry")
    }
    function appsScroll() {
      var records=[],names=[]
      for(var i=0;i<60;i++) records.push({name:"App"+(100+i),desktopId:"fixture.desktop"})
      for(i=0;i<70;i++) records.push({name:"process"+(100+i)})
      for(i=0;i<12;i++) names.push("saved"+i)
      fixture.appRule="exclude";fixture.appRecords=records;fixture.excludes=names
      backend.applySnapshot(fixture.snapshot());go("apps")
      var apps=page("Apps"),view=byName("vpnContentViewport"),manual=field(apps,"apps.customAppPlaceholder")
      function row() {return byName("vpnAppRow-App130")}
      function rowY() {return row().mapToItem(view,0,0).y}
      function holdStatus() {
        fixture.holdMethod="snapshot";backend.refreshSnapshot();wait(20)
        expect(fixture.held && fixture.held.method==="snapshot","Status read is in flight")
      }
      function checkPoll(control) {
        var before=view.contentY
        holdStatus()
        var keptFocus=control.activeFocus && control.enabled
        fixture.release(false);wait(45)
        equal(view.contentY,before,"A poll must not scroll to a previously focused control")
        expect(keptFocus && control.activeFocus,"Polling does not interrupt input or keyboard focus")
      }
      fill(manual,"ExactCase")
      for(i=0;i<7;i++) {mouseWheel(view,125,Math.floor(view.height/2),0,-120,Qt.NoButton);wait(65)}
      wait(400)
      expect(!view.moving && manual.mapToItem(view,0,manual.height).y<0,"Wheel moved past manual entry")
      checkPoll(manual)
      var polls=count("snapshot"),scrolled=view.contentY
      fixture.stateName="connected";backend.applySnapshot(fixture.snapshot())
      tryVerify(function(){return count("snapshot")>polls && !backend.activeRequestId},3000,"The open connected panel polls automatically")
      wait(40);equal(view.contentY,scrolled,"A real timer tick preserves the wheel position")
      fixture.stateName="disconnected";backend.applySnapshot(fixture.snapshot())
      equal(manual.text,"ExactCase")
      keyClick(Qt.Key_Tab);wait(35)
      var submit=button(apps,"apps.addApp")
      expect(submit.activeFocus && submit.mapToItem(view,0,0).y>=-1,"Tab still reveals the next control")
      var action=button(row(),"action.add")
      action.forceActiveFocus();wait(35)
      expect(rowY()>=-row().height && rowY()<view.height,"A new keyboard target is revealed")
      view.contentY=250;wait(30);checkPoll(action)
      for(i=0;i<3;i++) apps.windowToplevels=[{lastIpcObject:{class:"App110",title:"title"+i}}]
      wait(30)
      expect(action===button(row(),"action.add") && action.activeFocus,"Window title changes retain an unchanged row")
      view.contentY+=rowY()-130;wait(25)
      var before=rowY(),writes=count("apps.set")
      var reads=count("apps.list")
      holdStatus();mouseClick(action);wait(25)
      expect(apps.pending && !action.enabled,"The first queued edit locks the list even during polling")
      apps.addApp("Other")
      equal(count("apps.set"),writes,"The write waits for the status reply")
      fixture.release(false,"apps.set");wait(20)
      equal(fixture.held.params.revision,"fixture")
      // The backend can emit the new state before acknowledging the write.
      fixture.configRevision="after-add";backend.handleEvent("state",fixture.snapshot());wait(35)
      equal(rowY(),before,"An early state event cannot collapse the picker")
      fixture.release(false,"apps.list");wait(45)
      expect(fixture.held && fixture.held.method==="apps.list" && apps.pending,"Readback locks edits")
      equal(rowY(),before,"Readback keeps the visible app in place")
      apps.addApp("Other");equal(count("apps.set"),writes+1)
      fixture.release(false);wait(80)
      equal(count("apps.list"),reads+1,"The state event and write acknowledgement share one readback")
      equal(rowY(),before,"An exclusion inserted above the visible app does not move it")
      equal(JSON.stringify(backend.apps.exclude),JSON.stringify(names.concat(["App130"])))
      equal(JSON.stringify(backend.apps.include),'["chromium"]')
      equal(manual.text,"ExactCase","Selecting a suggestion preserves the manual draft")
      activate(byName("vpnOtherProcessesToggle"))
      var process=byName("vpnAppRow-process140")
      view.contentY+=process.mapToItem(view,0,0).y-140;wait(25)
      fixture.holdMethod="apps.list";mouseClick(button(process,"action.add"));wait(45)
      view.contentY+=210;wait(20)
      before=process.mapToItem(view,0,0).y
      fixture.release(false);wait(55)
      equal(byName("vpnAppRow-process140").mapToItem(view,0,0).y,before,"Readback respects more recent scrolling")
      expect(backend.apps.exclude.indexOf("process140")!==-1 && apps.otherProcessesExpanded)
      equal(count("apps.set"),writes+2,"Two distinct clicks send exactly two changes")
      holdStatus();apps.addApp("Stale")
      fixture.configRevision="other-profile";fixture.excludes=["Unrelated"]
      fixture.release(false,"apps.list");wait(40)
      equal(count("apps.set"),writes+2,"A queued edit cannot overwrite a newer profile")
      expect(apps.pending && !manual.visible,"A profile switch does not expose the previous list")
      fixture.release(false);wait(45)
      equal(JSON.stringify(backend.apps.exclude),'["Unrelated"]')
      fixture.holdMethod="apps.list";apps.addApp("App130");wait(40)
      expect(apps.pending && manual.visible,"A delayed confirmation keeps the disabled editor in place")
      fixture.release(true);wait(40)
      expect(!manual.visible && apps.pending,"Readback failure hides the stale list")
      activate(byName("vpnReloadApps"))
      equal(JSON.stringify(backend.apps.exclude),'["Unrelated","App130"]',"Retry displays the saved list without resubmitting")
      equal(count("apps.set"),writes+3)
      console.log("QML_PASS appsScroll wheel status focus window-titles exclusion readback queued-edits stale-profile")
    }
    function listPolling() {
      var rows=[]
      for(var i=0;i<20;i++) rows.push({id:"row"+i,name:"Fixture "+i,protocol:"vless",source:"manual",serverCount:1,enabled:true})
      fixture.servers=rows;fixture.subscriptions=rows;fixture.free=rows
      function check(view,control,offset) {
        control.forceActiveFocus();wait(35)
        expect(control.activeFocus,"List action has keyboard focus")
        view.contentY=offset;wait(25)
        var before=view.contentY
        fixture.holdMethod="snapshot";backend.refreshSnapshot();wait(15)
        var keptFocus=control.activeFocus && control.enabled
        fixture.release(false);wait(45)
        equal(view.contentY,before,"Polling must not pull the list to an offscreen action")
        expect(keptFocus && control.activeFocus,"A status read does not disable the focused list action")
      }
      for(var tab of ["servers","free","subscriptions"]) {
        go(tab)
        var view=byName(tab==="servers"?"vpnServerListViewport":"vpnContentViewport")
        expect(view.contentHeight>view.height*1.5,"Scrollable "+tab+" fixture")
        if(tab!=="subscriptions") {
          var row=byName(tab==="servers"?"vpnServerRow-row0":"vpnFreeRow-row0")
          check(view,fixture.find(row,function(x){return x.tooltipText===backend.tr("action.test")}),view.contentHeight-view.height)
        }
        if(tab==="servers") backend.serversTotal=21
        else if(tab==="free") backend.freeTotal=21
        else backend.subscriptionsTotal=21
        wait(30)
        check(view,byName("vpnLoadMore"+({servers:"Servers",free:"FreePool",subscriptions:"Subscriptions"})[tab]),0)
      }
      console.log("QML_PASS listPolling server-probes free-probes pagination")
    }
    function includeReviewInCapture() {
      // The preview renderer grabs only the root item's subtree. Include Qt's
      // overlay at the same origin after checking the actual popup and focus.
      expect(reviewPart("Cancel").activeFocus,"Review starts on Cancel")
      fixture.controlOverlay.parent=fixture
      fixture.controlOverlay.z=1000
      wait(35)
    }
    function reviewPart(name) {
      var element=fixture.find(fixture.controlOverlay,function(x){return x.objectName==="vpnReview"+name && x.visible})
      expect(element!==null,"Review control "+name)
      return element
    }
    function confirmAction(trigger,method,entryName) {
      var before=count(method)
      activate(trigger)
      equal(count(method),before,"Opening the review does not change settings")
      expect(reviewPart("Cancel").activeFocus,"Cancel is the safe default")
      equal(reviewPart("Name").text,entryName,"The review identifies the target")
      keyClick(Qt.Key_Escape);wait(40)
      equal(count(method),before)
      expect(trigger.activeFocus && consumer.opened,"Escape returns to the originating control")
      activate(trigger)
      backend.revision="changed";wait(15)
      expect(!reviewPart("Confirm").enabled,"Stale target is blocked")
      equal(reviewPart("Hint").text,backend.tr("review.changed"))
      activate(reviewPart("Cancel"));equal(count(method),before)
      backend.revision="fixture";wait(10)
      activate(trigger)
      click(reviewPart("Confirm"));wait(40)
      equal(count(method),before+1,"One explicit confirmation, one mutation")
    }
    function actions() {
      go("profiles");var p=page("Profiles");activate(button(p,"profiles.refresh"));var selects=fixture.all(p,function(x){return x.clicked!==undefined && x.accessibleLabel!==undefined && x.text===backend.tr("profiles.select") && x.enabled},[]);equal(selects.length,1);activate(selects[0],Qt.Key_Space);wait(20);equal(fixture.selectedProfile,"two");expect(backend.profiles[1].selected)
      go("diagnostics");p=page("Diagnostics");activate(button(p,"diagnostics.checkBtn"));equal(backend.diagnosticsItems.length,2)
      expect(byName("vpnDiagnosticsSetup").visible && p.results.length===1,"Setup is separate from completed checks")
      fixture.holdMethod="diagnostics.export";activate(button(p,"diagnostics.exportBtn"));equal(backend.diagnosticsExportPath,"");fixture.release(false);wait(20);expect(backend.diagnosticsExportPath.endsWith("fixture.zip"));expect(fixture.find(p,function(x){return x.objectName==="vpnNoticeText" && x.text.indexOf(backend.diagnosticsExportPath)!==-1})!==null)
      var copyPath=byName("vpnCopyPath")
      expect(copyPath.visible && copyPath.enabled,"Copy is offered for a completed export")
      fixture.failNext="diagnostics.export";activate(button(p,"diagnostics.exportBtn"));handledFailure(p,"diagnostics.exportFailed");equal(backend.diagnosticsExportPath,"");expect(!copyPath.visible,"A failed export leaves no stale copy action");activate(button(p,"diagnostics.exportBtn"));expect(backend.diagnosticsExportPath!=="");activate(fixture.find(p,function(x){return x.tooltipText===backend.tr("action.dismiss")}));equal(backend.diagnosticsExportPath,"")
      go("subscriptions");p=page("Subscriptions");var toggle=fixture.find(p,function(x){return x.toggled!==undefined});activate(toggle,Qt.Key_Space);wait(20);equal(backend.subscriptions[0].enabled,false);equal(fixture.find(p,function(x){return x.toggled!==undefined}).checked,false)
      expect(!fixture.find(p,function(x){return x.visible && x.text===backend.tr("subscriptions.refreshAll")}),"A single subscription does not need a duplicate refresh action")
      var refresh=fixture.find(p,function(x){return x.tooltipText===backend.tr("action.refresh")})
      fixture.holdMethod="subscriptions.refresh";activate(refresh)
      equal(byName("vpnRefreshResult-one").text,backend.tr("subscriptions.refreshing"))
      expect(refresh.busy && !refresh.enabled,"A row cannot issue a second refresh")
      fixture.release(false);wait(50)
      equal(byName("vpnRefreshResult-one").text,backend.tr("subscriptions.refreshed"))
      var remove=fixture.find(p,function(x){return x.tooltipText===backend.tr("action.remove")})
      confirmAction(remove,"subscriptions.remove",fixture.subscriptions[0].name);equal(backend.subscriptions.length,0)
      go("servers");p=page("Servers");var select=byName("vpnServerRow-sub");activate(select,Qt.Key_Space);wait(20);equal(fixture.selectedServer,"sub")
      activate(fixture.find(p,function(x){return x.tooltipText===backend.tr("action.test")}));activate(fixture.find(p,function(x){return x.tooltipText===backend.tr("action.verify")}));expect(backend.serverVerification.ok)
      remove=fixture.find(p,function(x){return x.tooltipText===backend.tr("action.remove") && x.visible});confirmAction(remove,"servers.remove",fixture.servers[0].name);equal(backend.servers.length,1)
      go("custom");p=page("CustomConfig");activate(button(p,"custom.activate"));wait(20);equal(fixture.selectedCustom,"two");remove=fixture.find(p,function(x){return x.tooltipText===backend.tr("action.remove")});confirmAction(remove,"custom.remove",fixture.configs[0].name);equal(backend.customConfigs.length,1)
      go("free");p=page("FreePool");activate(button(p,"free.refresh"));activate(fixture.find(p,function(x){return x.tooltipText===backend.tr("action.test")}));equal(backend.freeServers[0].latencyMs,42);activate(fixture.find(p,function(x){return x.tooltipText===backend.tr("action.verify")}));expect(backend.freeVerification.ok);confirmAction(button(p,"free.apply"),"free.apply",fixture.free[0].name);equal(fixture.selectedServer,"free")
      console.log("QML_PASS actions profiles-reload-select diagnostics-check-export-path-retry-dismiss subscription-enable-refresh-delete server-select-ping-verify-delete custom-activate-delete free-mock-refresh-ping-verify-apply")
    }
    function keyboard() {
      go("rules");var p=page("Rules"),area=byName("vpnRulesEditor")
      fill(area,"line");keyClick(Qt.Key_End);keyClick(Qt.Key_Return);keyClick(Qt.Key_X)
      equal(area.text,"line\nx","Enter inserts a newline in a multiline editor")
      keyClick(Qt.Key_Tab);wait(10);expect(button(p,"rules.saveBtn").activeFocus,"Tab leaves multiline editor for Apply")
      keyClick(Qt.Key_Backtab);wait(10);expect(area.activeFocus,"Shift+Tab returns to editor")
      var lines=[];for(var i=0;i<60;i++)lines.push("DOMAIN,example"+i+".invalid,proxy")
      fill(area,lines.join("\n"));keyClick(Qt.Key_End,Qt.ControlModifier);wait(15)
      var inner=fixture.find(area,function(x){return x.objectName==="vpnEditorViewport"})
      expect(inner.contentY>0,"Caret scrolls inside long editor")
      var outer=byName("vpnContentViewport"),point=area.mapToItem(outer,0,0)
      expect(point.y>=-1 && point.y+area.height<=outer.height+1,"Focused editor is revealed in page viewport")
      area.forceActiveFocus();keyClick(Qt.Key_Escape);wait(10);expect(!consumer.opened,"Escape from multiline editor")
      consumer.open();wait(25)
      go("subscriptions");click(button(page("Subscriptions"),"subscriptions.addTitle"));var url=field(page("Subscriptions"),"subscriptions.urlPlaceholder")
      url.forceActiveFocus();keyClick(Qt.Key_Escape);wait(10);expect(!consumer.opened,"Escape from secret field")
      consumer.open();wait(25);click(button(page("Subscriptions"),"action.cancel"))
      console.log("QML_PASS keyboard multiline-enter tab-backtab long-caret-inner-scroll focus-reveal escape-editor escape-secret")
    }
    function editingLayout(parent,emptyKey) {
      var cancels=fixture.all(parent,function(x){return x.visible && x.clicked!==undefined && x.accessibleLabel!==undefined && x.text===backend.tr("action.cancel")},[])
      equal(cancels.length,1,"An open form has one visible Cancel action")
      expect(fixture.find(parent,function(x){return x.visible && x.text===backend.tr(emptyKey)})===null,"An open form does not compete with its empty-state card")
    }
    function pointerForms() {
      fixture.subscriptions=[]
      go("subscriptions");var p=page("Subscriptions")
      click(button(p,"subscriptions.addTitle"));editingLayout(p,"subscriptions.empty");click(button(p,"action.add"));visibleNotice("subscriptions.missingUrl")
      fill(field(p,"subscriptions.namePlaceholder"),"Pointer fixture");fill(field(p,"subscriptions.urlPlaceholder"),"https://example.invalid/sub")
      click(button(p,"action.add"));expect(!p.showAddForm);visibleNotice("subscriptions.added")
      click(button(p,"subscriptions.addTitle"));click(button(p,"action.cancel"));expect(!p.showAddForm);expect(button(p,"subscriptions.addTitle").activeFocus,"Cancel returns focus to Add Subscription")
      fixture.servers=[]
      go("servers");p=page("Servers");click(button(p,"action.import"));editingLayout(p,"servers.empty");fill(byName("vpnServerImport"),"invalid")
      fixture.failNext="servers.import";click(button(p,"servers.importBtn"));handledFailure(p,"servers.invalidImport")
      fill(byName("vpnServerImport"),"vless://fixture@example.invalid:443");click(button(p,"servers.importBtn"));expect(!p.showImportBox)
      click(button(p,"action.import"));click(button(p,"action.cancel"));expect(!p.showImportBox);expect(button(p,"action.import").activeFocus,"Cancel returns focus to Import Server")
      fixture.configs=[]
      go("custom");p=page("CustomConfig");click(button(p,"custom.addTitle"));editingLayout(p,"custom.empty");fill(field(p,"custom.nameLabel"),"Pointer config");fill(byName("vpnCustomJson"),"{}")
      click(button(p,"action.import"));expect(!p.showImportForm);click(button(p,"custom.addTitle"));click(button(p,"action.cancel"));expect(!p.showImportForm);expect(button(p,"custom.addTitle").activeFocus,"Cancel returns focus to Import Configuration")
      go("rules");p=page("Rules");click(button(p,"rules.saveBtn"));visibleNotice("rules.saved");fill(byName("vpnRulesEditor"),'{"rules":[]}');click(button(p,"rules.importBtn"));visibleNotice("rules.importedSuccess");click(button(p,"rules.exportBtn"));equal(p.statusNotice,"rules.exportReady")
      go("settings");p=byName("vpnSettingsActions");click(button(p,"settings.save"));visibleNotice("settings.saved");click(button(p,"settings.revert"));visibleNotice("settings.reverted")
      go("apps");var group=byName("vpnRoutingChoice"),options=fixture.all(group,function(x){return x.clicked!==undefined && x.selected!==undefined},[])
      click(options[1]);equal(backend.routingMode,"full");click(options[0]);equal(backend.routingMode,"split")
      group=byName("vpnAppRuleChoice");options=fixture.all(group,function(x){return x.clicked!==undefined && x.selected!==undefined},[]);click(options[1]);equal(backend.routingAppsMode,"exclude");click(options[0]);equal(backend.routingAppsMode,"include")
      console.log("QML_PASS pointerForms submit-single-cancel no-competing-empty-card focus-return every-form native-routing-options")
    }
    function run() {
      var initial=JSON.stringify(geometry())
      if(fixture.suite==="compactLayout") compactLayout()
      else if(fixture.suite==="settingsFooter") settingsFooter()
      else if(fixture.suite==="errorDetails") errorDetails()
      else if(fixture.suite==="barContrast") barContrast()
      else if(fixture.suite==="dangerContrast") dangerContrast()
      else if(fixture.suite==="helperRecovery") helperRecovery()
      else if(fixture.suite==="rowProbes") rowProbes()
      else if(fixture.suite==="loading") loading()
      else if(fixture.suite==="names") names()
      else if(fixture.suite==="lazySections") lazySections()
      else if(fixture.suite==="serviceQueue") serviceQueue()
      else if(fixture.suite==="sessionLifetime") sessionLifetime()
      else if(fixture.suite==="sessionDataReattach") sessionDataReattach()
      else if(fixture.suite==="probesAndPreferences") probesAndPreferences()
      else if(fixture.suite==="subscriptions") subscriptions()
      else if(fixture.suite==="servers") serversImport()
      else if(fixture.suite==="serverAutoSelect") serverAutoSelect()
      else if(fixture.suite==="homeAutoConnect") homeAutoConnect()
      else if(fixture.suite==="custom") customImport()
      else if(fixture.suite==="rules") rules()
      else if(fixture.suite==="settings") settings()
      else if(fixture.suite==="routing") routing()
      else if(fixture.suite==="appsDiscovery") appsDiscovery()
      else if(fixture.suite==="appsScroll") appsScroll()
      else if(fixture.suite==="listPolling") listPolling()
      else if(fixture.suite==="actions") actions()
      else if(fixture.suite==="keyboard") keyboard()
      else if(fixture.suite==="pointerForms") pointerForms()
      else if(fixture.suite==="summary") { summary() }
      else if(fixture.suite==="brand") { brand() }
      else if(fixture.suite==="states") { states() }
      else if(fixture.suite==="layoutFit") { layoutFit() }
      else if(fixture.suite==="focusCues") { focusCues() }
      else if(fixture.suite==="homeReturn") { homeReturn() }
      else if(fixture.suite==="geometry") {
        var tabs=["servers","subscriptions","apps","rules","settings","diagnostics","free","profiles","custom"]
        for(var i=0;i<tabs.length;i++) {
          consumer.setDisplayMode("simple");wait(35)
          var item=byName("vpnTab-"+tabs[i])
          if(i%2===0) click(item);else activate(item,Qt.Key_Enter)
          equal(consumer.currentTab,tabs[i],"Real list navigation")
          equal(consumer.mode,"advanced")
          equal(JSON.stringify(geometry()),initial,"Fixed card and back navigation on every section")
          expect(byName("vpnBack").activeFocus,"Entry focuses back control")
          click(byName("vpnBack"));equal(consumer.mode,"simple")
          expect(item.activeFocus,"Back restores originating row focus")
        }
        go("subscriptions");click(button(page("Subscriptions"),"subscriptions.addTitle"));click(button(page("Subscriptions"),"action.cancel"));go("apps")
        console.log("QML_PASS geometry all-tabs-editor-return")
      }
      equal(JSON.stringify(geometry()),initial,"Advanced frame and navigation stay fixed")
      var focus=fixture.find(consumer,function(x){return x.visible && x.isPassword!==undefined})
      if(focus) focus.forceActiveFocus();keyClick(Qt.Key_Escape);wait(10);expect(!consumer.opened,"Escape closes panel from form focus")
      consumer.open();wait(40)
      console.log("QML_RESULT",fixture.suite,"PASS",JSON.stringify(geometry()))
    }
    function homeReturn() {
      go("custom")
      var target=fixture.find(consumer,function(x){return x.objectName==="vpnTab-custom"}),viewport=fixture.find(consumer,function(x){return x.objectName==="vpnHomeNavigationViewport"}),focusExtent=null
      function recordExtent() {
        if(target.activeFocus && focusExtent===null) focusExtent={height:viewport.contentHeight,bottom:target.mapToItem(viewport.contentItem,0,0).y+target.height}
      }
      target.activeFocusChanged.connect(recordExtent)
      consumer.setDisplayMode("simple");wait(40)
      target.activeFocusChanged.disconnect(recordExtent)
      expect(focusExtent!==null && focusExtent.height>=focusExtent.bottom,"Restored row fits the content extent when focus arrives")
      target.forceActiveFocus();wait(40)
      var point=target.mapToItem(viewport,0,0)
      expect(point.y>=-1 && point.y+target.height<=viewport.height+1,"The final home row is initially revealed")
      backend.lastError="Late status detail (fixture). ".repeat(20);wait(40)
      point=target.mapToItem(viewport,0,0)
      expect(point.y>=-1 && point.y+target.height<=viewport.height+1,"Content growth preserves the focused home row")
      backend.clearLastError();wait(40)
      point=target.mapToItem(viewport,0,0)
      expect(point.y>=-1 && point.y+target.height<=viewport.height+1,"Content shrink preserves the focused home row")
      consumer.setDisplayMode("simple");wait(40)
      expect(target.activeFocus,"Repeated home entry retains the selected row")
      point=target.mapToItem(viewport,0,0)
      expect(point.y>=-1 && point.y+target.height<=viewport.height+1,"Repeated home entry reveals an already-focused row")
      consumer.openSection("servers");wait(35);consumer.setDisplayMode("simple");wait(40)
      target=byName("vpnTab-servers");point=target.mapToItem(viewport,0,0)
      expect(target.activeFocus && point.y>=-1 && point.y+target.height<=viewport.height+1,"Changing section restores its visible home row")
      console.log("QML_PASS homeReturn repeated-home reveal-already-focused changed-section")
    }
    function visibleTooltip(label) {
      return fixture.controlOverlay && fixture.find(fixture.controlOverlay,function(x){return x.visible && x.text===label})
    }
    function hoverTooltip(item,label,leave) {
      var nativeButton=fixture.find(item,function(x){return x.iconText!==undefined && x.tooltipText!==undefined})
      expect(nativeButton!==null,"Hint uses the native Button")
      equal(nativeButton.tooltipText,label,"Localized hint reaches the native Button")
      mouseMove(item,item.width/2,item.height/2)
      for(var n=0;n<60 && !visibleTooltip(label);n++) wait(25)
      expect(visibleTooltip(label),"Actual native tooltip opens on hover: "+label)
      if(leave!==false) {
        mouseMove(fixture,1,1)
        for(var n=0;n<30 && visibleTooltip(label);n++) wait(25)
        expect(!visibleTooltip(label),"Native tooltip closes after pointer leaves")
      }
    }
    function focusCues() {
      function cue(owner) {
        var mark=fixture.find(owner,function(x){return x.objectName==="vpnFocusCue" && x.parent===owner})
        expect(mark!==null,"Focus cue exists")
        return mark
      }
      go("subscriptions");var p=page("Subscriptions")
      click(button(p,"subscriptions.addTitle"))
      var name=field(p,"subscriptions.namePlaceholder"),url=field(p,"subscriptions.urlPlaceholder")
      url.focusInput();wait(15)
      expect(cue(url).visible,"URL field identifies focus")
      equal(String(cue(url).color),String(Commons.Color.accent),"Focus cue inherits theme accent")
      equal(cue(url).width,Commons.Style.space(2),"Focus cue uses theme spacing")
      keyClick(Qt.Key_Tab);wait(15)
      var eye=fixture.find(url,function(x){return x.tooltipText===backend.tr("subscriptions.showUrl")})
      expect(eye!==null && cue(eye).visible,"Secret-eye action identifies keyboard focus")
      hoverTooltip(eye,backend.tr("subscriptions.showUrl"))
      expect(!cue(url).visible,"The eye action does not also mark the whole field")
      keyClick(Qt.Key_Tab);wait(15)
      expect(cue(name).visible,"Tab leaves the secret field for optional Name")
      keyClick(Qt.Key_Tab);wait(15)
      expect(button(p,"action.add").activeFocus,"Tab leaves Name for Add")
      keyClick(Qt.Key_Backtab);wait(15)
      expect(cue(name).visible,"Shift+Tab returns to Name")
      keyClick(Qt.Key_Backtab);wait(15)
      expect(cue(eye).visible,"Shift+Tab returns to the secret-eye action")
      keyClick(Qt.Key_Backtab);wait(15)
      expect(cue(url).visible,"Shift+Tab returns from the eye to the URL input")
      keyClick(Qt.Key_Return);wait(15)
      expect(cue(name).visible,"Enter in URL explicitly focuses optional Name")
      activate(name);visibleNotice("subscriptions.missingUrl")
      var notice=fixture.find(p,function(x){return x.objectName==="vpnNoticeText" && x.visible})
      expect(url.activeFocus && cue(url).visible && !cue(notice.parent).visible,"Feedback points directly to the incorrect field")
      keyClick(Qt.Key_Tab);wait(15)
      expect(!cue(url).visible,"URL focus cue clears when Tab moves to the eye")
      click(button(p,"action.cancel"))
      for(var hint of [["vpnClose","action.close"],["vpnBack","home.back"],["vpnLanguage","language.change"]])
        hoverTooltip(byName(hint[0]),backend.tr(hint[1]))
      var toggle=fixture.find(p,function(x){return x.compact===false && x.toggled!==undefined})
      expect(toggle!==null && toggle.Accessible.name.indexOf(fixture.subscriptions[0].name)!==-1 && toggle.label===backend.tr("subscriptions.showServers"),"Visible and accessible subscription labels identify the action and source")
      go("apps")
      var choices=fixture.all(page("Apps"),function(x){return typeof x.naturalRowWidth==="function"},[])
      var choice=choices[0];choice.forceActiveFocus();wait(15)
      var marks=fixture.all(choice,function(x){return x.objectName==="vpnFocusCue" && x.visible},[])
      equal(marks.length,1,"Only the current option receives a focus cue")
      keyClick(Qt.Key_Right);wait(15)
      marks=fixture.all(choice,function(x){return x.objectName==="vpnFocusCue" && x.visible},[])
      equal(marks.length,1,"Arrow focus moves without adding a second cue")
      go("settings")
      var descriptions=fixture.all(page("Settings"),function(x){return x.objectName==="vpnToggleDescription" && x.visible},[])
      expect(descriptions.length>=2 && byName("vpnUnsupportedSettings").visible,"Setting explanations remain visible")
      for(var text of descriptions) {
        equal(String(text.color),String(Commons.Color.popups.text),"Description uses readable theme text")
        expect(text.contentWidth<=text.width+1,"Description wraps within its width")
      }
      var text=descriptions[0],toggle=text.parent.parent,checked=toggle.checked,before=count("settings.set")
      mouseClick(text);wait(15);expect(toggle.checked!==checked,"Description click still toggles the local draft")
      expect(cue(toggle).visible,"Description click focuses the complete native setting")
      mouseClick(text);wait(15);equal(toggle.checked,checked,"Description click can restore the draft")
      equal(count("settings.set"),before,"Description click does not save settings")
      console.log("QML_PASS focusCues native-hover-hints notice-focus theme-accent tab-transfer eye choice named-toggle readable-wrapped-descriptions")
    }
    function layoutFit() {
      var originalWidth=fixture.width
      fixture.width=400
      fixture.free=[];fixture.subscriptions=[];fixture.profiles=[];fixture.configs=[]
      backend.freeServers=[];backend.subscriptions=[];backend.profiles=[];backend.customConfigs=[];backend.diagnosticsItems=[]
      for (var entry of [["free","FreePool","free.empty"],["subscriptions","Subscriptions","subscriptions.empty"],["profiles","Profiles","profiles.empty"],["custom","CustomConfig","custom.empty"]]) {
        go(entry[0])
        var text=fixture.find(page(entry[1]),function(x){return x.text===backend.tr(entry[2])})
        expect(text!==null,"Empty-state text exists: "+entry[0])
        expect(text.width<=page(entry[1]).width-30,"Empty-state width stays inside card: "+entry[0])
        expect(text.contentWidth<=text.width+1,"Empty-state message wraps: "+entry[0])
        expect(text.parent.implicitHeight+30<=text.parent.parent.height+1,"Empty-state card contains text: "+entry[0])
      }
      for (var tab of ["apps","rules"]) {
        go(tab)
        var choices=fixture.all(consumer,function(x){return x.visible && typeof x.naturalRowWidth==="function"},[])
        for(var choice of choices) {
          var buttons=fixture.all(choice,function(x){return String(x.objectName).indexOf("vpnChoice-")===0},[])
          for(var option of buttons) expect(option.width+1>=option.implicitWidth,"Native choice label has room: "+option.text+" width="+option.width+" natural="+option.implicitWidth+" stacked="+choice.stacked+" available="+choice.width+" total="+choice.naturalRowWidth())
          if(choice.stacked) {
            choice.forceActiveFocus();choice.focusedIndex=0;keyClick(Qt.Key_Down);equal(choice.focusedIndex,1,"Stacked choices accept Down")
          }
        }
      }
      fixture.width=originalWidth
      console.log("QML_PASS layoutFit wrapped-empty-states native-choice-width vertical-key-navigation")
    }
    function states() {
      consumer.setDisplayMode("simple");wait(35)
      var hero=byName("vpnHero"),button=byName("vpnConnect"),arc=fixture.find(consumer,function(x){return x.objectName==="vpnConnectingArc"})
      // Exercise expanded artwork here; compactLayout covers panel density.
      hero.compact=false
      backend.state="disconnected";backend.backendMissing=false;backend.capabilities={connect:false};wait(20)
      expect(!button.enabled,"Connect disabled without capability")
      backend.capabilities={connect:true};wait(20);expect(button.enabled,"Connect enabled only with capability")
      backend.busy=true;backend.activeOperation="servers.list";wait(20)
      expect(!hero.busy && !arc.visible,"Collection reads must not show VPN connection progress")
      expect(!button.enabled,"Backend operation still gates Connect admission")
      backend.busy=false;backend.activeOperation="";wait(20)
      backend.state="connected";wait(20);equal(byName("vpnStateTitle").text,backend.tr("state.connected"));expect(button.enabled,"Disconnect available")
      expect(String(hero.stateColor)===String(Commons.Color.accent),"Success ring")
      backend.state="error";backend.lastError=backend.tr("error.timeout");wait(20);expect(String(hero.stateColor)===String(Commons.Color.urgent),"Error ring");equal(hero.availability,backend.tr("error.timeout"),"Error reason is visible")
      backend.state="unavailable";backend.backendMissing=false;backend.helperPresent=true;backend.starting=false;backend.revision="";backend.snapshotLoaded=false;backend.capabilities={connect:false};backend.lastError=backend.tr("error.timeout");wait(20)
      equal(hero.availability,backend.tr("error.timeout"),"Unavailable state preserves the actual timeout reason")
      expect(!hero.initializing && barStateProbe.visualState==="unavailable","Timeout is not indefinite startup")
      backend.lastError="";wait(20)
      expect(hero.initializing,"Running helper without a snapshot is initializing")
      equal(byName("vpnStateTitle").text,backend.tr("backend.starting"),"Startup has its own title")
      equal(hero.availability,backend.tr("backend.startingDetail"),"Startup describes local status reading")
      expect(!hero.busy && !arc.visible,"Service startup never simulates a VPN handshake")
      var savedServers=backend.servers,savedSubscriptions=backend.subscriptions
      backend.servers=[];backend.subscriptions=[];wait(15);expect(!hero.needsSetup,"Startup does not show a premature empty-configuration prompt")
      backend.servers=savedServers;backend.subscriptions=savedSubscriptions
      equal(barStateProbe.visualState,"starting","The actual bar binding recognizes startup")
      equal(String(barStateProbe.preferredInk),String(Commons.Color.bar.text),"Bar mark keeps the bar text role")
      expect(Contrast.ratio(barStateProbe.inkColor,barStateProbe.barSurface,Commons.Color.background)>=3,"Startup shield remains readable")
      equal(String(hero.stateColor),String(Commons.Color.muted),"Startup hero is neutral")
      backend.capabilities={connect:true};wait(20);expect(!button.enabled,"Startup never enables Connect from stale capability")
      backend.starting=true;backend.helperPresent=false;wait(20);expect(hero.initializing,"Process startup is covered too")
      backend.starting=false;backend.helperPresent=true;backend.revision="";backend.snapshotLoaded=true;backend.unavailableReasonCode="runtime-capabilities";wait(20)
      equal(hero.availability,backend.tr("backend.reason.runtime-capabilities"),"A known unavailable snapshot shows its reason")
      expect(!hero.initializing,"A known unavailable snapshot does not look like startup")
      backend.unavailableReasonCode=null;backend.helperPresent=false;wait(20)
      equal(hero.availability,backend.tr("backend.notRunning"),"Stopped helper retains its distinct message")
      backend.state="unavailable";backend.backendMissing=true;backend.capabilities={connect:false};wait(20);expect(!button.enabled,"Missing backend cannot connect")
      expect(hero.availability.indexOf(backend.tr("backend.installHint"))!==-1,"Honest install hint")
      backend.backendInstallState="approval_required";wait(20)
      equal(hero.availability,backend.tr("backend.approvalRequired"),"Explain missing system approval")
      expect(!backend.canInstallBackend && !button.enabled,"Approval is required before offering installation")
      backend.backendInstallState="unknown";wait(20)
      equal(String(byName("vpnStateTitle").color),String(Commons.Color.popups.text),"Unavailable titles use contrasting popup text")
      var shield=fixture.find(byName("vpnStateBadge"),function(x){return x.text!==undefined})
      equal(String(shield.color),String(Commons.Color.popups.text),"Unavailable shield uses contrasting popup text")
      backend.backendMissing=false;backend.state="connecting";backend.lastError="";backend.busy=true;backend.activeOperation="connect";wait(30)
      expect(!button.enabled,"Connecting cannot duplicate")
      var start=arc.rotation;wait(130);expect(Math.abs(arc.rotation-start)>1,"Connecting arc moves")
      console.log("QML_MOTION",start,arc.rotation,"after130ms")
      if(fixture.motionOutputPrefix) {
        byName("vpnContentViewport").contentY=0
        for(var i=0;i<3;i++) {
          var saved=false
          fixture.grabToImage(function(result) { saved=result.saveToFile(fixture.motionOutputPrefix+i+".png") })
          wait(30);expect(saved,"Offscreen frame saved");wait(150)
        }
      }
      // Startup FileViews schedule one delayed Hyprland token refresh. Let that
      // read finish before testing the user's later reduced-motion preference.
      wait(250)
      tryVerify(function() {return !Commons.Style.refreshTimer.running && !(Commons.Style.hyprctlProc || Commons.Style.animationsProc).running},2000,"Host motion startup settled")
      Commons.Style.reduceMotion=true;wait(25);expect(!hero.motionEnabled,"Hero sees host reducedMotion="+Commons.Style.reduceMotion);start=arc.rotation;wait(130);equal(arc.rotation,start,"Reduced motion stops rotation")
      Commons.Style.reduceMotion=false
      backend.activeOperation="";backend.busy=false;backend.state="disconnected";backend.capabilities={connect:true}
      for (var previousState of ["connecting", "connected"]) {
        fixture.stateName=previousState;backend.applySnapshot(fixture.snapshot())
        backend.serversLoaded=true;backend.subscriptionsLoaded=true;backend.appsLoaded=true
        backend.activeOperation=previousState==="connecting"?"connect":"";backend.busy=previousState==="connecting"
        var beforeRecovery=fixture.messages.length
        backend.backendExited(1);wait(20)
        equal(backend.state,"unavailable","Exit discards the former connection state")
        expect(!hero.connected && !hero.busy && !arc.visible && !button.enabled,"Exit never retains a connected or busy appearance")
        equal(hero.availability,backend.tr("backend.retrying",[1]),"Exit explains the retry")
        expect(!backend.serversLoaded && !backend.subscriptionsLoaded && !backend.appsLoaded,"Exit invalidates collection readiness")
        fixture.stateName="disconnected";backend.backendStarted()
        // The real Process is disabled; deliver its startup snapshot over the inert transport.
        backend.refreshSnapshot(function() {backend.backendReady()})
        tryVerify(function() {return backend.serversLoaded && backend.subscriptionsLoaded && backend.appsLoaded},2000,"Open Home reloads after startup readiness")
        expect(button.enabled && !hero.connected && !hero.busy,"Recovered Home permits a new explicit connection")
        expect(fixture.messages.slice(beforeRecovery).every(function(method) {return ["snapshot","servers.list","subscriptions.list","apps.list"].indexOf(method)!==-1}),"Recovery only reads data")
      }
      var beforeReconcile=count("snapshot")
      fixture.holdMethod="routing.set";backend.setRouting("full","include");backend.busy=true;wait(20)
      expect(!button.enabled,"In-flight backend work gates Home")
      fixture.release(true)
      tryVerify(function(){return !backend.activeOperation && !backend.busy},2000,"Error reconciles a missing final idle event")
      equal(count("snapshot"),beforeReconcile+1,"Error performs one reconciliation read")
      expect(button.enabled && !hero.busy && !arc.visible,"Failed mutation cannot strand Home")
      equal(backend.lastErrorText,backend.tr("form.failed"),"Reconciliation preserves the mutation error")
      backend.clearLastError()
      go("settings");var beforeSettings=count("settings.get")
      backend.backendReady()
      tryVerify(function() {return count("settings.get")===beforeSettings+1},2000,"Startup readiness reloads the open advanced section")
      consumer.close();wait(20);var beforeClosed=fixture.messages.length
      backend.backendReady();wait(20)
      equal(fixture.messages.length,beforeClosed,"Closed panels do not refresh on readiness")
      consumer.open();wait(30);consumer.openSection("apps");wait(30)
      console.log("QML_PASS states disconnected-connected-error-unavailable-connecting disabled-capability rotation-reduced-motion crash-recovery dropped-idle-event-reconciliation open-section closed-panel")
    }
    function summary() {
      consumer.setDisplayMode("simple");wait(30)
      var initial=JSON.stringify(geometry()),original=fixture.includes.slice()
      for (var locale of ["en","ru"]) {
        backend.setLocale(locale);wait(15)
        for (var exclude of [false,true]) {
          backend.routingAppsMode=exclude ? "exclude" : "include"
          for (var count of [0,1,2,3,4,5,7,13,14,16,23,24,27]) {
            var names=["chromium","steam"]
            while(names.length<count) names.push("ExactCase"+names.length)
            names=names.slice(0,count)
            backend.apps={include:names,exclude:names,runningApps:fixture.appRecords};backend.appsLoaded=true;wait(5)
            var route=locale==="ru" ? (exclude?"напрямую":"через VPN") : (exclude?"direct":"via VPN")
            var rest=locale==="ru" ? (exclude?"через VPN":"напрямую") : (exclude?"via VPN":"direct")
            var expected
            if(!count) expected=backend.tr(exclude ? "home.appsEmptyExclude" : "home.appsEmpty")
            else if(locale==="ru") expected=(count===1 ? "Chromium — " : count===2 ? "Chromium и Steam — " : "Chromium, Steam и ещё "+(count-2)+" — ")+route+". Остальные — "+rest+"."
            else expected=(count===1 ? "Chromium " : count===2 ? "Chromium and Steam " : "Chromium, Steam and "+(count-2)+" more ")+route+". Other apps "+rest+"."
            equal(byName("vpnRoutingSummary").text,expected,"Rendered summary: "+locale+"/"+exclude+"/"+count)
            equal(JSON.stringify(backend.apps.include),JSON.stringify(names),"Exact process keys preserved")
            equal(JSON.stringify(geometry()),initial,"Summary does not resize the panel")
          }
        }
      }
      backend.routingAppsMode=fixture.appRule;backend.setLocale(fixture.locale)
      backend.apps={include:original,exclude:fixture.excludes,runningApps:fixture.appRecords};wait(15)
      console.log("QML_PASS summary real-Text both-locales include-exclude 0-1-2-many CLDR-boundaries exact-keys stable-geometry")
    }
    function brand() {
      equal(String(VpnUi.Brand.background), String(Commons.Color.popups.background),"Mascot follows host surface")
      consumer.setDisplayMode("simple");wait(30)
      equal(byName("vpnStateTitle").font.family, Commons.Style.font.family,"Content inherits host font")
      click(byName("vpnChangeServer"));equal(consumer.currentTab,"servers");equal(consumer.mode,"advanced")
      click(byName("vpnBack"));equal(consumer.mode,"simple")
      fixture.servers=[];fixture.subscriptions=[];backend.servers=[];backend.subscriptions=[];backend.activeServer="";backend.serversLoaded=true;backend.subscriptionsLoaded=true;backend.apps={include:[],exclude:[],runningApps:[]};backend.appsLoaded=true;wait(25)
      var firstRunMessages = fixture.messages.length
      expect(!fixture.find(consumer,function(x){return x.objectName==="vpnConnect" && x.visible}),"First run hides the unusable Connect action")
      expect(!fixture.find(consumer,function(x){return x.objectName==="vpnHomeServerName" && x.visible}),"No empty server placeholder")
      var serverAction=byName("vpnSetupServer"), feedAction=byName("vpnSetupSubscription")
      equal(serverAction.width,feedAction.width,"Both setup actions have equal width")
      equal(serverAction.accessibleLabel,backend.tr("firstRun.addServer"))
      click(serverAction);expect(page("Servers").showImportBox && byName("vpnServerImport").activeFocus,"First-run opens the import editor")
      click(byName("vpnBack"));wait(30)
      activate(byName("vpnSetupSubscription"))
      expect(page("Subscriptions").showAddForm && field(page("Subscriptions"),"subscriptions.urlPlaceholder").activeFocus,"First-run opens the URL editor")
      expect(!fixture.messages.slice(firstRunMessages).some(function(m){return ["connect","servers.autoConnect","servers.import","subscriptions.add"].indexOf(m)>=0}),"No setup side effects")
      var language=byName("vpnLanguage"),start=backend.locale
      activate(language,Qt.Key_Space);expect(backend.locale!==start,"Language cycles")
      backend.setLocale(fixture.locale);wait(20)
      var close=byName("vpnClose");activate(close);expect(!consumer.opened,"Close action")
      consumer.open();wait(30);go("apps")
      console.log("QML_PASS brand host-luminance host-font change-server first-run language close")
    }
    function compactLayout() {
      var originalWidth=fixture.width,originalHeight=fixture.height,originalServers=fixture.servers
      var sizes=[[440,704],[440,550],[440,448],[440,764],[440,656]]
      function inside(item,view,label) {
        var p=item.mapToItem(view,0,0)
        expect(p.y>=-1 && p.y+item.height<=view.height+1,label+" is visible without panel scrolling")
      }
      for(var size of sizes) {
        fixture.width=size[0];fixture.height=size[1]
        consumer.setDisplayMode("simple",true);backend.clearLastError();wait(35)
        var view=byName("vpnContentViewport"),primary=byName("vpnConnect"),server=byName("vpnHomeServerName"),title=byName("vpnStateTitle")
        if(size[1]===764) expect(byName("vpnTab-apps").height>=Commons.Style.space(48),"Normal panel uses the extra space for easier targeting")
        for(var state of ["disconnected","connected","connecting","error","unavailable"]) {
          backend.state=state;backend.activeOperation=state==="connecting"?"connect":""
          backend.telemetry=state==="connected"?{connectedSinceUnixMs:Date.now()-65000,downloadBytes:1048576,uploadBytes:2097152}:null
          backend.snapshotLoaded=true;backend.starting=false;backend.helperPresent=true
          backend.unavailableReasonCode=state==="unavailable"?"runtime-capabilities":null
          backend.lastError=state==="error"?backend.tr("error.timeout"):"";wait(25)
          inside(primary,view,"Primary action "+state+" "+size[1]);inside(server,view,"Current server "+state);inside(title,view,"Status "+state)
          if(state==="unavailable") {
            var repair=byName("vpnHomeErrorDetails")
            expect(repair.expanded && repair.text === backend.tr("backend.reason.runtime-capabilities"),
                   "Package recovery guidance is visible without opening details")
          }
          equal(view.contentY,0,"Home never scrolls as a whole")
          if(size[1]>=704 && state!=="unavailable") {
            var homeView=byName("vpnHomeNavigationViewport")
            for(var tab of ["servers","subscriptions","apps","rules","settings","diagnostics","free","profiles","custom"])
              inside(byName("vpnTab-"+tab),homeView,"Home entry "+tab+" "+state+" "+size[1])
          }
        }
        backend.state="error";backend.activeOperation="";backend.lastError="Technical fixture detail. ".repeat(150);wait(25)
        var nav=byName("vpnHomeNavigationViewport"),notice=byName("vpnHomeErrorDetails")
        var primaryY=primary.mapToItem(view,0,0).y,serverY=server.mapToItem(view,0,0).y
        notice.expanded=true;wait(25);nav.contentY=Math.max(0,nav.contentHeight-nav.height);wait(25)
        equal(primary.mapToItem(view,0,0).y,primaryY,"Expanded errors cannot displace Connect")
        equal(server.mapToItem(view,0,0).y,serverY,"Expanded errors cannot displace the current server")
        inside(primary,view,"Connect after inner scrolling");inside(server,view,"Server after inner scrolling")
        backend.clearLastError();backend.state="disconnected";backend.unavailableReasonCode=null;wait(20)
        consumer.close();consumer.open();wait(25)
        equal(nav.contentY,0,"Fresh Home open resets the inner scroll position")
        inside(byName("vpnTab-settings"),nav,"Settings entry "+size[1])
        go("settings");inside(byName("vpnSettingsSave"),byName("vpnSettingsDock"),"Save "+size[1])
      }
      fixture.servers=[]
      for(var i=0;i<100;i++) fixture.servers.push({id:"row"+i,name:"Server "+i,protocol:"vless",source:"manual",removable:true})
      fixture.selectedServer="row0";fixture.height=448;go("servers");backend.listServers(0,100);wait(40)
      var view=byName("vpnContentViewport"),list=byName("vpnServerListViewport"),search=field(page("Servers"),"servers.searchPlaceholder")
      var searchY=search.mapToItem(view,0,0).y
      expect(list.contentHeight>list.height,"One hundred servers scroll inside their list")
      list.contentY=list.contentHeight-list.height;wait(25)
      equal(search.mapToItem(view,0,0).y,searchY,"Search remains fixed while the list scrolls")
      equal(view.contentY,0,"Selecting servers does not scroll the panel")
      var row=byName("vpnServerRow-row99");row.forceActiveFocus();wait(30);inside(row,list,"Last server keyboard focus")
      keyClick(Qt.Key_Space);wait(35);equal(fixture.selectedServer,"row99","Last server can be selected by keyboard")
      fill(search,"Server 42");wait(30)
      expect(byName("vpnServerRow-row42")!==null,"Pinned search filters the list")
      var serversPage=page("Servers")
      serversPage.openImportForm();backend.lastError="Technical fixture detail. ".repeat(150);wait(30)
      var serverError=byName("vpnServersError");serverError.expanded=true;wait(30)
      var importSubmit=button(serversPage,"servers.importBtn")
      importSubmit.forceActiveFocus();wait(30)
      inside(importSubmit,view,"Import submit after an expanded error")
      expect(list.height>=importSubmit.height,"An expanded error leaves space for form actions")
      serversPage.cancelForm();backend.clearLastError()
      fixture.servers=originalServers;fixture.selectedServer="manual";backend.listServers(0,100)
      backend.telemetry=null
      fixture.width=originalWidth;fixture.height=originalHeight;consumer.setDisplayMode("simple",true);wait(30)
      console.log("QML_PASS compactLayout five-heights five-states pinned-primary-server-status expanded-errors save 100-servers search keyboard-selection")
    }
    function settingsFooter() {
      go("settings")
      var p=page("Settings"),view=byName("vpnContentViewport"),footer=byName("vpnSettingsActions")
      var save=byName("vpnSettingsSave"),revert=byName("vpnSettingsRevert")
      var originalWidth=fixture.width,originalHeight=fixture.height
      for(var size of [[440,764],[400,560],[500,800]]) {
        fixture.width=size[0];fixture.height=size[1];wait(40)
        var previousY=-1
        for(var fraction of [0,0.5,1]) {
          view.contentY=Math.max(0,view.contentHeight-view.height)*fraction;wait(25)
          for(var action of [save,revert]) {
            var point=action.mapToItem(view.parent,0,0)
            expect(point.y>=view.y+view.height && point.y+action.height<=view.parent.height,"Settings action stays below the scroll area")
          }
          var y=footer.mapToItem(view,0,0).y
          expect(view.clip && y>=view.height,"Scrolling content never passes behind the pinned controls")
          if(previousY>=0) expect(Math.abs(y-previousY)<0.1,"Footer stays pinned during scrolling")
          previousY=y
        }
        var editor=byName("vpnSettingsCidrs"),editorBottom=editor.mapToItem(view,0,editor.height).y
        expect(editorBottom<footer.mapToItem(view,0,0).y,"Final editor can scroll clear of the pinned actions")
      }
      fixture.width=originalWidth;fixture.height=originalHeight;view.contentY=0;wait(30)
      var editor=byName("vpnSettingsCidrs")
      editor.forceActiveFocus();wait(35)
      expect(editor.mapToItem(view,0,editor.height).y<=footer.mapToItem(view,0,0).y+1,"Pinned actions do not obscure the focused editor")
      view.contentY=0;wait(20)
      var mtu=fixture.find(p,function(x){return x.placeholderText==="1420"})
      fill(mtu,"1400");fixture.holdMethod="settings.set";click(save)
      expect(p.pending && !save.enabled && !revert.enabled,"Footer respects pending settings")
      fixture.release(false);wait(30);equal(fixture.savedSettings.mtu,1400,"Pinned Save commits the draft")
      fill(mtu,"1500");click(revert);equal(mtu.text,"1400","Pinned Revert restores the acknowledged values")
      fill(mtu,"41");view.contentY=view.contentHeight-view.height;wait(25)
      click(save);wait(50);visibleNotice("settings.invalidMtu")
      expect(mtu.activeFocus && mtu.mapToItem(view,0,0).y>=0,"An invalid field returns into view")
      var ink=fixture.find(p,function(x){return x.objectName==="vpnNoticeText" && x.visible && x.text===backend.tr("settings.invalidMtu")})
      expect(ink.mapToItem(view,0,ink.height).y<footer.mapToItem(view,0,0).y,"The footer does not cover the validation tip")
      click(revert)
      backend.lastError=backend.tr("error.timeout");wait(35)
      var point=save.mapToItem(view.parent,0,0)
      expect(point.y>=view.y+view.height && point.y+save.height<=view.parent.height,"A global notice does not displace the footer")
      backend.clearLastError()
      var available=view.height
      go("rules")
      expect(!footer.visible && view.height>available,"Other sections reclaim the dock")
      go("settings")
      expect(footer.visible && view.height===available,"Returning to settings reserves the action area")
      console.log("QML_PASS settingsFooter fixed-actions top-middle-bottom three-sizes save-pending-revert editor-clearance")
    }
    function errorDetails() {
      consumer.setDisplayMode("simple",true);wait(30)
      var longError=backend.tr("error.timeout")+" "+"Technical fixture detail. ".repeat(150)
      backend.lastError=longError;wait(35)
      var primary=byName("vpnConnect"),notice=byName("vpnHomeErrorDetails")
      var disclosure=fixture.find(notice,function(x){return x.objectName==="vpnNoticeDisclosure"})
      var initial=primary.mapToItem(byName("vpnContentViewport"),0,0).y
      expect(initial>=0 && initial+primary.height<byName("vpnContentViewport").height,"Connect stays in the first viewport with a long error")
      expect(!notice.expanded)
      activate(disclosure,Qt.Key_Space);expect(notice.expanded,"Space expands Home details")
      equal(primary.mapToItem(byName("vpnContentViewport"),0,0).y,initial,"Details do not move Connect")
      expect(notice.mapToItem(primary,0,0).y>=primary.height,"Primary action precedes Home details")
      var details=fixture.find(notice,function(x){return x.objectName==="vpnNoticeDetails"})
      equal(details.text,longError,"Full error is retained and selectable")
      expect(details.readOnly && details.selectByMouse)
      details.forceActiveFocus();keyClick(Qt.Key_End,Qt.ControlModifier);wait(25)
      var detailViewport=details.parent
      while(detailViewport && detailViewport.contentY===undefined) detailViewport=detailViewport.parent
      expect(detailViewport && detailViewport.contentY>0,"Keyboard can reach the end of bounded details")
      click(disclosure);expect(!notice.expanded,"Pointer collapses details")
      go("servers")
      notice=fixture.find(consumer,function(x){return x.visible && x.hasDetails===true && x.detailsOnly===false})
      expect(notice!==null)
      disclosure=fixture.find(notice,function(x){return x.objectName==="vpnNoticeDisclosure"})
      var importButton=fixture.find(page("Servers"),function(x){return x.text==="+ "+backend.tr("action.import")})
      var search=field(page("Servers"),"servers.searchPlaceholder")
      var importY=importButton.mapToItem(byName("vpnContentViewport"),0,0).y
      activate(disclosure);expect(notice.expanded,"Return expands global error details")
      equal(importButton.mapToItem(byName("vpnContentViewport"),0,0).y,importY,"Error disclosure cannot move primary actions")
      expect(importButton.mapToItem(notice,0,importButton.height).y<=0,"Import precedes expanded error details")
      expect(search.mapToItem(notice,0,search.height).y<=0,"Search precedes expanded error details")
      expect(notice.height<Commons.Style.space(260),"Expanded error has a bounded height")
      var point=importButton.mapToItem(byName("vpnContentViewport"),0,0)
      expect(point.y>=0 && point.y+importButton.height<=byName("vpnContentViewport").height,"Import stays visible with expanded details")
      backend.lastError=backend.tr("error.timeout");wait(25)
      expect(!notice.expanded && !notice.hasDetails,"New short error resets disclosure")
      equal(fixture.find(notice,function(x){return x.objectName==="vpnNoticeText"}).text,backend.tr("error.timeout"),"Short error remains specific")
      backend.clearLastError()
      console.log("QML_PASS errorDetails bounded-summary full-selectable-details pointer-keyboard primary-visibility")
    }
    function barContrast() {
      for(var state of ["disconnected","connected","connecting","error","unavailable","missing","starting"]) {
        backend.state=state==="missing" || state==="starting"?"unavailable":state
        backend.backendMissing=state==="missing";backend.starting=state==="starting"
        backend.helperPresent=state!=="unavailable" && state!=="starting";backend.snapshotLoaded=state!=="starting"
        backend.lastError="";wait(20)
        equal(barStateProbe.visualState,state,"Actual bar state")
        var passes=Contrast.ratio(barStateProbe.preferredInk,barStateProbe.barSurface,Commons.Color.background)>=3
        equal(String(barStateProbe.inkColor),String(passes?barStateProbe.preferredInk:Commons.Color.bar.text),"Bar retains its role unless measured contrast fails")
        expect(Contrast.ratio(barStateProbe.inkColor,barStateProbe.barSurface,Commons.Color.background)>=3,"Bar shield meets icon contrast: "+state)
      }
      backend.backendMissing=false;backend.starting=false;backend.applySnapshot(fixture.snapshot());wait(20)
      console.log("QML_PASS barContrast seven-states measured-host-bar-surface fallback")
    }
    function dangerContrast() {
      for(var destination of [["servers","Servers"],["subscriptions","Subscriptions"],["custom","CustomConfig"]]) {
        go(destination[0])
        var danger=fixture.find(page(destination[1]),function(x){return x.visible && x.variant==="danger"})
        expect(danger!==null,"Delete exists on "+destination[0])
        var control=fixture.find(danger,function(x){return x.foreground!==undefined && x.iconText!==undefined})
        var urgentPasses=Contrast.ratio(Commons.Color.urgent,danger.surfaceColor,Commons.Color.popups.background)>=4.5
        equal(String(control.foreground),String(urgentPasses?Commons.Color.urgent:Commons.Color.popups.text),"Delete keeps urgent ink unless its measured contrast fails")
        expect(Contrast.ratio(control.foreground,danger.surfaceColor,Commons.Color.popups.background)>=4.5,"Delete remains readable on its actual row surface")
      }
      console.log("QML_PASS dangerContrast delete-urgent-role measured-surface-fallback three-pages")
    }
    function helperRecovery() {
      consumer.setDisplayMode("simple",true);wait(25)
      backend.backendExited(0);wait(25)
      var hero=byName("vpnHero")
      expect(hero.recovering && !byName("vpnConnect").enabled,"Recovery never enables Connect")
      equal(String(hero.stateColor),String(Commons.Color.muted),"Recovery uses a neutral ring")
      equal(hero.availability,backend.tr("backend.retrying"),"Home describes recovery without an exit code")
      equal(byName("vpnStateTitle").text,backend.tr("backend.starting"),"Recovery has a plain startup title")
      go("diagnostics")
      equal(byName("vpnLastHelperExit").text,backend.tr("backend.exited",[0]),"Diagnostics retains the actual zero exit code")
      backend.backendStarted();backend.refreshSnapshot();wait(35)
      equal(backend.lastExitCode,0,"Last exit remains available after recovery")
      consumer.setDisplayMode("simple",true);wait(20)
      expect(!hero.recovering,"A valid snapshot clears the recovery state")
      console.log("QML_PASS helperRecovery neutral-home zero-exit-diagnostics snapshot-recovery")
    }
    function rowProbes() {
      fixture.servers=[{id:"one",name:"Probe one",source:"manual",protocol:"vless"},{id:"two",name:"Probe two",source:"manual",protocol:"vless"}]
      fixture.free=[{id:"one",name:"Free one",protocol:"vless"},{id:"two",name:"Free two",protocol:"vless"}]
      // Load the Free Pool rows before the later transport deadline exercise.
      go("free")
      for(var scope of ["servers","free"]) {
        go(scope)
        for(var kind of ["test","verify"]) {
          var row=byName((scope==="servers"?"vpnServerRow-":"vpnFreeRow-")+"two")
          var control=fixture.find(row,function(x){return x.tooltipText===backend.tr("action."+kind)})
          fixture.holdMethod=scope+"."+kind;click(control)
          equal(row.probeOperation,kind,"Only the active row owns the operation")
          expect(control.busy && !control.enabled,"Running probe spins and cannot be submitted twice")
          equal(byName("vpnProbeOperation-two").text,backend.tr(kind+".pending"),"The operation is named")
          expect(fixture.find(page(scope==="servers"?"Servers":"FreePool"),function(x){return x.visible && x.objectName==="vpnProbeOperation-one"})===null,"Other rows have no pending caption")
          fixture.release(kind==="verify");wait(35)
          expect(fixture.find(consumer,function(x){return x.visible && x.objectName==="vpnProbeOperation-two"})===null,"Success and failure clear row feedback")
        }
        fixture.holdMethod=scope+".test"
        row=byName((scope==="servers"?"vpnServerRow-":"vpnFreeRow-")+"one")
        click(fixture.find(row,function(x){return x.tooltipText===backend.tr("action.test")}))
        backend.checkDeadlines(Date.now()+2000000);wait(30)
        expect(fixture.find(consumer,function(x){return x.visible && x.objectName==="vpnProbeOperation-one"})===null,"Deadline clears row feedback")
        fixture.release(false);wait(20)
        // A deadline closes admission until the helper restarts.
        backend.backendExited(1);backend.backendStarted();backend.refreshSnapshot();wait(35)
      }
      console.log("QML_PASS rowProbes target-row named-test-verify spinner success-failure-timeout")
    }
    function loading() {
      fixture.subscriptions=[];backend.subscriptions=[];fixture.free=[];backend.freeServers=[]
      fixture.profiles=[];backend.profiles=[];fixture.configs=[];backend.customConfigs=[];backend.diagnosticsItems=[]
      for(var destination of [["subscriptions","Subscriptions","subscriptions.list"],["free","FreePool","free.list"],["profiles","Profiles","profiles.list"],["custom","CustomConfig","custom.list"],["diagnostics","Diagnostics","diagnostics.check"]]) {
        var key=destination[0],method=destination[2]
        fixture.holdMethod=method;go(key)
        var p=page(destination[1])
        expect(p.loading,"Held read is loading: "+key)
        expect(fixture.find(p,function(x){return x.visible && x.text===backend.tr(key+".loading")})!==null,"Loading names the current operation: "+key)
        expect(fixture.find(p,function(x){return x.visible && x.text===backend.tr(key+".empty")})===null,"No premature empty prompt: "+key)
        fixture.release(true);wait(30)
        expect(!p.loading && p.loadFailed,"Read failure is distinct: "+key)
        expect(fixture.find(p,function(x){return x.visible && x.text===backend.tr(key+".empty")})===null,"Failed read is not confirmed empty: "+key)
        fixture.holdMethod=method;consumer.refreshTab(key);wait(30);expect(p.loading)
        fixture.release(false);wait(30)
        expect(!p.loading && !p.loadFailed,"Successful reply ends loading: "+key)
        if(key!=="diagnostics") expect(fixture.find(p,function(x){return x.visible && x.text===backend.tr(key+".empty")})!==null,"Empty prompt follows confirmed reply: "+key)
      }
      console.log("QML_PASS loading held-reply failure retry confirmed-empty five-pages")
    }
    function names() {
      var name="Shared prefix " .repeat(12)+"END-IDENTIFIER:65535"
      fixture.servers=[{id:"manual",name:name,source:"manual",protocol:"vless"}]
      fixture.subscriptions=[{id:"one",name:name,enabled:true}]
      fixture.includes=[name]
      fixture.appRecords=[{name:"long-process-".repeat(12)+"END",displayName:name,desktopId:"fixture.desktop"}]
      fixture.free=[{id:"free",name:name,protocol:"vless"}]
      fixture.profiles=[{id:"one",name:name}];fixture.configs=[{id:"one",name:name}]
      for(var destination of [["servers","Servers"],["subscriptions","Subscriptions"],["apps","Apps"],["free","FreePool"],["profiles","Profiles"],["custom","CustomConfig"]]) {
        go(destination[0])
        if (destination[0]!=="apps") {
          var wrapped=fixture.find(page(destination[1]),function(x){return x.text===name && x.wrapMode===Text.Wrap})
          expect(wrapped!==null && wrapped.visible && !wrapped.truncated && wrapped.lineCount>1,"Complete, wrapped name on "+destination[0])
          expect(wrapped.paintedWidth<=wrapped.width+1,"Name stays inside its row on "+destination[0])
          continue
        }
        var label=fixture.find(page(destination[1]),function(x){return x.text===name && x.elide===Text.ElideMiddle})
        expect(label!==null && label.truncated,"Long identifier keeps its end on "+destination[0])
        label.forceActiveFocus();wait(450)
        expect(visibleTooltip(name),"Full identifier is visible on keyboard focus: "+destination[0])
        byName("vpnBack").forceActiveFocus();wait(20)
        mouseMove(label,label.width/2,label.height/2);wait(450)
        expect(visibleTooltip(name),"Full identifier is visible on hover: "+destination[0])
        mouseMove(consumer,1,1);wait(20)
      }
      fixture.configs=[{id:"one",name:"Same name"},{id:"two",name:"Same name"},{id:"three",name:"https://example.invalid/fixture"}]
      backend.listCustom();wait(50)
      var configuration=page("CustomConfig")
      expect(configuration.labels.one!==configuration.labels.two,"Two identical display labels get distinct positions")
      equal(configuration.labels.three,backend.tr("entry.hidden"),"An imported URI is never shown as a name")
      console.log("QML_PASS names full-width wrapped-identifiers duplicate-labels private-URI keyboard-hover")
    }
    function probesAndPreferences() {
      go("servers")
      consumer.settings={mode:"advanced",showLatency:false,locale:fixture.locale}
      barStateProbe.settings={showLatency:false,locale:fixture.locale}
      wait(25)
      var measuredHeight=byName("vpnServerRow-manual").height
      equal(byName("vpnServerRow-sub").height,measuredHeight,"Known and unknown latency keep the same row height")
      var pills=fixture.all(page("Servers"),function(x){return x.known!==undefined && x.latency!==undefined},[])
      expect(pills.length>0,"Real list latency pills exist")
      for(var pill of pills) expect(!pill.visible,"Latency preference hides real list pills")
      backend.state="connected";wait(15)
      expect(barStateProbe.barTooltip.indexOf(backend.tr("latency.ms",[42]))===-1,"Disabled latency is absent from bar tooltip")
      consumer.settings={mode:"simple",showLatency:true,locale:fixture.locale}
      barStateProbe.settings={showLatency:true,locale:fixture.locale}
      wait(25)
      equal(fixture.find(consumer,function(x){return x.objectName==="vpnServerRow-manual"}).height,measuredHeight,"Latency preference does not resize rows")
      backend.configMode="custom";backend.activeServer="Custom configuration (fixture)"
      consumer.setDisplayMode("simple");wait(25)
      equal(byName("vpnHomeServerName").text,backend.activeServer,"Custom mode does not display the stale selected server")
      equal(barStateProbe.activeServerItem,null,"Custom mode does not borrow a stale server ping")
      backend.activeServer="Custom configuration with a long matching prefix "+("ABCDE".repeat(12))+" 42";wait(20)
      equal(byName("vpnChangeServer").tooltipText,backend.activeServer,"A truncated name is available from the switch control")
      click(byName("vpnChangeServer"));equal(consumer.currentTab,"custom","Change follows the active config type")
      backend.configMode="generated";backend.state="disconnected";fixture.servers=[];fixture.selectedServer="";backend.servers=[];backend.serversLoaded=true
      consumer.setDisplayMode("simple");wait(20)
      var manualConnect=fixture.find(consumer,function(x){return x.objectName==="vpnConnect"})
      expect(manualConnect && !manualConnect.visible && !manualConnect.enabled,"Empty subscription cannot connect")
      expect(byName("vpnSetupSubscription").visible && byName("vpnSetupSubscription").text===backend.tr("home.manageFeeds"))
      var refreshes=count("subscriptions.refresh")
      activate(byName("vpnSetupSubscription"))
      equal(consumer.currentTab,"subscriptions","Empty source opens subscription management")
      equal(count("subscriptions.refresh"),refreshes,"Opening subscription management does not fetch private URLs")
      consumer.setDisplayMode("simple");wait(25)
      var connects=count("connect");backend.connect();equal(count("connect"),connects,"Quick bar path also rejects an empty configuration");backend.clearLastError()
      fixture.servers=[{id:"manual",name:"Probe fixture",source:"manual",protocol:"vless",latencyMs:0}];backend.servers=fixture.servers
      go("servers");wait(20)
      var row=byName("vpnServerRow-manual"),test=fixture.find(row,function(x){return x.tooltipText===backend.tr("action.test")})
      fixture.holdMethod="servers.test";click(test)
      expect(!test.enabled,"A second click cannot enqueue another probe")
      fixture.release(false);wait(25)
      expect(byName("vpnServersTestResult").text.indexOf(backend.tr("latency.ms",[42]))!==-1,"Successful ping is visible")
      backend.serverTest={id:"manual",reachable:false,latencyMs:null};wait(15)
      expect(byName("vpnServersTestResult").text.indexOf(backend.tr("test.unmeasured",["Probe fixture"]))!==-1,"Null ping is distinguished from never tested")
      backend.serverTest={id:"manual",errorCode:"timeout"};wait(15)
      expect(byName("vpnServersTestResult").text.indexOf(backend.tr("test.timeout",["Probe fixture"]))!==-1,"Timeout is explicit")
      consumer.setDisplayMode("simple");wait(20)
      backend.setLastError("error.timeout", [], "", "servers.verify")
      backend.setLocale("en");wait(15)
      equal(backend.lastErrorText,backend.tr("error.timeout"),"Local error displays in English")
      backend.setLocale("ru");wait(15)
      equal(backend.lastErrorText,backend.tr("error.timeout"),"Stored local error follows locale changes")
      equal(byName("vpnHero").availability,backend.tr("error.timeout"),"Home displays the translated stored error")
      go("servers");wait(20)
      backend.serverTest={id:"manual",reachable:true,latencyMs:null};wait(15)
      equal(byName("vpnServersTestResult").text,backend.tr("test.reachable",["Probe fixture"]),"Reachable result does not infer a probe kind")
      go("free")
      backend.freeServers=[{id:"free",name:"Fresh basic probe",protocol:"vless",status:"unknown",latencyMs:42}]
      backend.freeTest={id:"free",reachable:true,latencyMs:42};wait(15)
      expect(fixture.find(page("FreePool"),function(x){return x.known!==undefined && x.latency!==undefined}).visible,"Fresh successful Test is visible before a list refresh")
      var freeHeight=byName("vpnFreeRow-free").height
      backend.freeTest=null
      for (var status of ["tlsfailed", "implausible", "timeout", "unreachable", "unknown"]) {
        backend.freeServers=[{id:"free",name:"Rejected probe",protocol:"vless",status:status,latencyMs:10}]
        wait(15)
        var rejectedPill=fixture.find(page("FreePool"),function(x){return x.known!==undefined && x.latency!==undefined})
        equal(byName("vpnFreeRow-free").height,freeHeight,"Unknown free latency keeps the row height")
        expect(!rejectedPill.visible,"Rejected free probe must not regain a latency pill: "+status)
      }
      for (var status of ["ok", "slow", "verified"]) {
        backend.freeServers=[{id:"free",name:"Accepted probe",protocol:"vless",status:status,latencyMs:42}]
        wait(15)
        var acceptedPill=fixture.find(page("FreePool"),function(x){return x.known!==undefined && x.latency!==undefined})
        equal(byName("vpnFreeRow-free").height,freeHeight,"Known free latency keeps the row height")
        expect(acceptedPill.visible,"Accepted free probe keeps its latency pill: "+status)
      }
      backend.setLocale(fixture.locale);backend.clearLastError()
      console.log("QML_PASS probesAndPreferences real-latency-controls custom-state-and-navigation empty-subscription probe-pending-results")
    }
    function lazySections() {
      var probe=lazyPanelFactory.createObject(fixture)
      expect(probe!==null,"Home probe created from the real Panel")
      var names=["Servers","Subscriptions","FreePool","Apps","Profiles","Rules","CustomConfig","Settings","Diagnostics"]
      function section(name) {return fixture.find(probe,function(x){return x.objectName==="vpn"+name+"View"})}
      for(var name of names) equal(section(name),null,"Unvisited section is absent: "+name)
      probe.open();wait(30)
      for(var name of names) equal(section(name),null,"First Home open keeps sections uncreated: "+name)
      probe.navigate("subscriptions","add");wait(35)
      var subscriptions=section("Subscriptions")
      expect(subscriptions!==null && subscriptions.showAddForm,"Navigation creates and opens a subscription draft")
      var input=field(subscriptions,"subscriptions.namePlaceholder");input.text="Retained draft"
      for(var name of names) if(name!=="Subscriptions") equal(section(name),null,"Only the visited section exists: "+name)
      probe.openSection("settings");wait(35)
      expect(section("Settings")!==null,"Settings created on demand")
      probe.openSection("subscriptions");wait(35)
      equal(section("Subscriptions"),subscriptions,"Visited section keeps the same instance")
      equal(input.text,"Retained draft","Back navigation retains an unfinished draft")
      expect(subscriptions.showAddForm,"The retained form remains open")
      probe.navigate("servers","import");wait(35)
      expect(section("Servers").showImportBox,"Navigation creates and opens server import")
      probe.close();probe.open();wait(35)
      equal(section("Subscriptions"),subscriptions,"Close/reopen retains visited sections")
      probe.setDisplayMode("simple");wait(35)
      equal(probe.mode,"simple","Back reaches Home")
      var tabs=["servers","subscriptions","free","apps","profiles","rules","custom","settings","diagnostics"]
      for(var i=0;i<tabs.length;i++) {probe.openSection(tabs[i]);wait(25);expect(section(names[i])!==null,"Every section can be created: "+tabs[i])}
      probe.destroy();wait(30)
      console.log("QML_PASS lazySections absent-unvisited forms retain-drafts same-instance reopen all-sections")
    }
    function sessionDataReattach() {
      consumer.setDisplayMode("simple");consumer.close();wait(30)
      fixture.selectedServer="sub";fixture.stateName="connecting";fixture.serverBusy=true
      backend.servers=[];backend.subscriptions=[];backend.serversLoaded=false;backend.subscriptionsLoaded=false;backend.appsLoaded=false
      backend.applySnapshot(fixture.snapshot());backend.clearLastError();fixture.messages=[]
      consumer.open();wait(90)
      equal(count("servers.list"),0,"Reattach must not lose server reads to a detached connect's busy slot")
      equal(count("subscriptions.list"),0,"Subscription reads wait for the service operation")
      equal(count("apps.list"),0,"Application reads wait for the service operation")
      fixture.stateName="connected";fixture.serverBusy=false;backend.applySnapshot(fixture.snapshot());wait(100)
      expect(backend.serversLoaded && backend.subscriptionsLoaded && backend.appsLoaded,"Idle transition restores all Home data without reopening")
      var selected=backend.servers.find(function(x){return x.selected})
      expect(selected && selected.source==="subscription","Reattach preserves the selected server's source metadata")
      backend.disconnect();wait(50)
      equal(backend.state,"disconnected")
      expect(byName("vpnConnect").enabled,"A completed detached connect does not strand the next Connect action")
      console.log("QML_PASS sessionDataReattach connecting busy deferred-reads selected-source next-connect")
    }

    function sessionLifetime() {
      consumer.setDisplayMode("simple")
      fixture.stateName="connected"
      fixture.sessionTelemetry={connectedSinceUnixMs:Date.now()-65000,downloadBytes:1048576,uploadBytes:2097152}
      backend.applySnapshot(fixture.snapshot());backend.clearLastError();wait(35)
      var status=byName("vpnSessionTelemetry")
      expect(status.text.indexOf("1.0")!==-1 && status.text.indexOf("2.0")!==-1,"Live TUN totals render")
      var since=backend.telemetry.connectedSinceUnixMs
      backend.backendExited(1);wait(10)
      equal(backend.telemetry,null,"Lost service invalidates telemetry")
      expect(!status.visible,"Unknown session cannot keep showing live counters")
      backend._startFailureReported=false
      backend.applySnapshot(fixture.snapshot());backend.clearLastError();wait(30)
      equal(backend.telemetry.connectedSinceUnixMs,since,"Reattach restores the session clock")
      expect(status.visible,"Reattached telemetry renders")
      fixture.stateName="connecting";backend.applySnapshot(Object.assign(fixture.snapshot(),{busy:true}));wait(15)
      backend.refreshSnapshot();wait(35)
      // The fixture snapshot is the authoritative server result.
      equal(backend.telemetry,null,"Connecting is not connected telemetry")
      backend.activeRequestId="";backend.activeOperation="";wait(20)
      click(byName("vpnCancelOperation"));wait(30)
      equal(count("disconnect"),1,"Reattached connect cancels through urgent disconnect")
      equal(backend.state,"disconnected","Cancel observes the service's disconnected result")
      fixture.stateName="connected";backend.applySnapshot(fixture.snapshot());backend.clearLastError();wait(30)
      console.log("QML_PASS sessionLifetime detach reattach live-counters unknown session-clock")
    }

    function serviceQueue() {
      var watchdog=null
      for (var resource of backend.resources) if(resource.objectName==="vpnDeadlineWatchdog") watchdog=resource
      expect(watchdog!==null,"Service owns the deadline watchdog")
      wait(30);equal(Object.keys(backend._pendingCallbacks).length,0)
      // Exercise the real startup Timer without a process; processDisabled stays true.
      backend.state="unavailable";backend.startDeadlineMs=25;backend.starting=true
      tryVerify(function(){return !backend.starting},500,"Native start deadline ends Starting")
      equal(backend.lastErrorKey,"backend.startTimeout","Start deadline has explicit feedback")
      equal(fixture.find(consumer,function(x){return x.objectName==="vpnHero"}).initializing,false,"Hero leaves startup after the deadline")
      expect(backend.retryCount>0,"Native start deadline schedules a managed retry")
      backend._startFailureReported=false;backend.startDeadlineMs=5000;backend.backendStarted()
      backend.applySnapshot(fixture.snapshot());backend.clearLastError();wait(20)
      equal(watchdog.running,false,"Idle watchdog is stopped")
      fixture.holdMethod="snapshot";backend.refreshSnapshot();wait(15)
      equal(watchdog.running,true,"Ordinary pending starts the watchdog")
      fixture.release(false);wait(20)
      equal(watchdog.running,false,"Terminal response stops the idle watchdog")
      fixture.holdMethod="snapshot";backend.sendRequest("snapshot",{},null,null,true);wait(15)
      equal(watchdog.running,true,"Urgent-only pending starts the watchdog")
      fixture.release(false);wait(20)
      equal(watchdog.running,false,"Last urgent response stops the watchdog")
      consumer.setDisplayMode("simple");wait(25);backend.state="connected"
      fixture.holdMethod="snapshot";backend.refreshSnapshot();wait(15)
      backend.checkDeadlines(Date.now()+2000000);wait(15)
      equal(backend.state,"connected","Stalled requests do not overwrite the reported VPN state")
      var notice=byName("vpnTransportNotice")
      equal(notice.text,backend.tr("home.recoverySteps"),"Instructions remain available without a round trip")
      for(var state of ["connecting","disconnecting","connected"]) {
        backend.state=state;wait(15)
        expect(notice.visible,"Transport failure stays visible during "+state)
      }
      expect(!fixture.find(consumer,function(x){return x.objectName==="vpnConnect" && x.visible}),"Unavailable controls are hidden")
      equal(byName("vpnStateTitle").text,backend.tr("home.stalled"))
      equal(byName("vpnStateDetail").text,backend.tr("home.stalledHint"))
      expect(!barStateProbe.isConnected && !barStateProbe.canToggle && barStateProbe.markBadge,"Bar respects the same transport state")
      expect(barStateProbe.barTooltip.indexOf(backend.tr("home.stalled"))!==-1,"Tooltip explains why controls are missing")
      expect(!byName("vpnHomeRoutingChoice").enabled,"Stalled transport cannot edit routing")
      expect(!fixture.find(consumer,function(x){return x.objectName==="vpnSessionTelemetry" && x.visible}),"Frozen counters are hidden")
      var writes=fixture.messages.length
      var guide=button(notice,"home.showRecovery")
      click(guide);expect(notice.expanded && byName("vpnNoticeDetails").text===backend.tr("home.recoverySteps"))
      activate(guide);expect(!notice.expanded && notice.visible,"Collapsing the guide preserves the warning")
      equal(fixture.messages.length,writes,"Reading recovery instructions cannot issue service commands")
      expect(backend.transportStalled,"Disclosure does not reopen transport admission")
      equal(byName("vpnStateTitle").text,backend.tr("home.stalled"),"Collapsing the guide cannot advertise a live VPN")
      equal(backend.disconnect(),null,"A requested action fails fast while stalled");wait(20)
      expect(notice.visible,"The guide remains available after rejection")
      equal(watchdog.running,false,"Deadline finalization stops the watchdog")
      expect(backend.transportStalled,"A missing terminal closes admission")
      fixture.held=null;fixture.holdMethod=""
      backend.backendExited(1);wait(15)
      expect(!notice.visible,"Recovery steps clear with the stalled session")
      equal(watchdog.running,false,"Exit cleanup leaves no watchdog work")
      backend.backendStarted();wait(15)
      equal(watchdog.running,false,"A settled restarted helper is idle")
      backend.clearLastError();consumer.setDisplayMode("advanced");backend.applySnapshot(fixture.snapshot());wait(25)
      console.log("QML_PASS serviceQueue startup-deadline idle ordinary urgent deadline exit recovery watchdog")
    }
    function prepareCapture() {
      if(fixture.capture==="home" || fixture.capture==="home-bottom" || fixture.capture==="first-run" || fixture.capture==="empty-feed") {
        consumer.setDisplayMode("simple",true);wait(25)
        // Capture entry has no focused navigation item; native return-focus is tested separately.
        consumer.forceActiveFocus();wait(10)
        if(fixture.capture==="empty-feed") {
          fixture.servers=[];backend.servers=[];backend.activeServer="";backend.serversLoaded=true;backend.subscriptionsLoaded=true;wait(25)
        }
        if(fixture.capture==="first-run") {
          fixture.servers=[];fixture.subscriptions=[];backend.servers=[];backend.subscriptions=[];backend.activeServer="";backend.serversLoaded=true;backend.subscriptionsLoaded=true;backend.apps={include:[],exclude:[],runningApps:[]};backend.appsLoaded=true;wait(25)
        }
        byName("vpnContentViewport").contentY=0
      }

      else if(fixture.capture.indexOf("simple")===0) {consumer.setDisplayMode("simple");wait(25);if(fixture.capture==="simple-full") {fixture.route="full";backend.applySnapshot(fixture.snapshot());wait(20)}}
      else if(fixture.capture==="transport-stalled" || fixture.capture==="transport-recovery") {
        consumer.setDisplayMode("simple");wait(30);backend.state=fixture.stateName
        fixture.holdMethod="snapshot";backend.refreshSnapshot();wait(15)
        backend.checkDeadlines(Date.now()+2000000);wait(30)
        if(fixture.capture==="transport-recovery") {
          activate(button(byName("vpnTransportNotice"),"home.showRecovery"))
          wait(30)
        }
        consumer.forceActiveFocus();byName("vpnContentViewport").contentY=0
      }
      else if(fixture.capture==="server-import-error") {
        go("servers");page("Servers").openImportForm()
        backend.lastError="Technical fixture detail. ".repeat(150);wait(30)
        byName("vpnServersError").expanded=true;wait(30)
        button(page("Servers"),"servers.importBtn").forceActiveFocus();wait(30)
      }
      else if(fixture.capture==="connected") {backend.state="connected";wait(20)}
      else if(fixture.capture==="full") {fixture.route="full";backend.applySnapshot(fixture.snapshot());wait(20)}
      else if(fixture.capture==="subscription-invalid") {consumer.openSubscriptionForm();wait(20);var p=page("Subscriptions");fill(field(p,"subscriptions.namePlaceholder"),"Fixture subscription");fill(field(p,"subscriptions.urlPlaceholder"),"invalid");activate(field(p,"subscriptions.namePlaceholder"))}
      else if(fixture.capture==="subscription-form") {consumer.openSubscriptionForm();wait(20);var p=page("Subscriptions");fill(field(p,"subscriptions.namePlaceholder"),"Fixture subscription");fill(field(p,"subscriptions.urlPlaceholder"),"https://example.invalid/sub")}
      else if(fixture.capture==="subscription-tooltip") {consumer.openSubscriptionForm();wait(30);var p=page("Subscriptions"),url=field(p,"subscriptions.urlPlaceholder"),eye=fixture.find(url,function(x){return x.tooltipText===backend.tr("subscriptions.showUrl")});hoverTooltip(eye,backend.tr("subscriptions.showUrl"),false)}
      else if(fixture.capture==="subscription-pending") {consumer.openSubscriptionForm();wait(20);var p=page("Subscriptions");fill(field(p,"subscriptions.namePlaceholder"),"Fixture subscription");fill(field(p,"subscriptions.urlPlaceholder"),"https://example.invalid/sub");fixture.holdMethod="subscriptions.add";activate(field(p,"subscriptions.namePlaceholder"));expect(p.pending,"Pending form capture uses the actual held request")}
      else if(fixture.capture==="rules-focus") {go("rules");byName("vpnRulesEditor").forceActiveFocus();wait(20)}
      else if(fixture.capture==="settings-focus") {go("settings");fixture.find(page("Settings"),function(x){return x.toggled!==undefined && typeof x.description==="string" && x.description.length>0 && x.enabled}).forceActiveFocus();wait(20)}
      else if(fixture.capture==="rules-invalid") {go("rules");fill(byName("vpnRulesEditor"),"invalid rule");fixture.failNext="rules.set";keyClick(Qt.Key_Return,Qt.ControlModifier);wait(35)}
      else if(fixture.capture==="server-invalid") {go("servers");click(button(page("Servers"),"action.import"));fill(byName("vpnServerImport"),"invalid server");fixture.failNext="servers.import";keyClick(Qt.Key_Return,Qt.ControlModifier);wait(35)}
      else if(fixture.capture==="custom-invalid") {go("custom");click(button(page("CustomConfig"),"custom.addTitle"));fill(field(page("CustomConfig"),"custom.nameLabel"),"Fixture config");fill(byName("vpnCustomJson"),"{");keyClick(Qt.Key_Return,Qt.ControlModifier);wait(20)}
      else if(fixture.capture==="settings-invalid") {go("settings");fill(fixture.find(page("Settings"),function(x){return x.placeholderText==="1420"}),"abc");keyClick(Qt.Key_Return);wait(20)}
      else if(fixture.capture==="rules-export") {go("rules");activate(button(page("Rules"),"rules.exportBtn"))}
      else if(fixture.capture==="diagnostics-export") {go("diagnostics");activate(button(page("Diagnostics"),"diagnostics.exportBtn"))}
      else if(fixture.capture==="apps-bottom") {go("apps")}
      else if(fixture.capture==="apps-full") {fixture.route="full";backend.applySnapshot(fixture.snapshot());go("apps")}
      else if(fixture.capture==="apps-reload") {go("apps");fixture.failNext="apps.list";backend.getApps();wait(35)}
      else if(fixture.capture==="apps-exclude") {fixture.appRule="exclude";backend.applySnapshot(fixture.snapshot());go("apps")}
      else if(fixture.capture==="custom-remove" || fixture.capture==="custom-replace") {
        go("custom")
        var configs=page("CustomConfig")
        if(fixture.capture==="custom-remove") activate(fixture.find(configs,function(x){return x.tooltipText===backend.tr("action.remove")}))
        else {
          click(button(configs,"custom.addTitle"))
          fill(field(configs,"custom.nameLabel"),fixture.configs[0].name)
          fill(byName("vpnCustomJson"),"{}")
          activate(button(configs,"action.import"))
        }
        includeReviewInCapture()
      }
      else if(fixture.capture==="free-review") {
        go("free");var pool=page("FreePool")
        activate(button(pool,"free.check"));activate(button(pool,"free.apply"))
        includeReviewInCapture()
      }
      else if(fixture.capture==="server-mixed") {
        go("servers");page("Servers").openImportForm();wait(20)
        fill(byName("vpnServerImport"),"vless://fixture@example.invalid:443#Fixture\ninvalid row")
        keyClick(Qt.Key_Return,Qt.ControlModifier);wait(35)
      }
      else if(fixture.capture==="subscription-refresh") {
        go("subscriptions");fixture.holdMethod="subscriptions.refresh"
        activate(fixture.find(page("Subscriptions"),function(x){return x.tooltipText===backend.tr("action.refresh")}))
      }
      if(fixture.scrollBottom) {var view=byName("vpnContentViewport");view.contentY=Math.max(0,view.contentHeight-view.height);wait(15)}
    }
  }
}
