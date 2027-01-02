pragma ComponentBehavior: Bound
import QtQuick
import qs.Ui as Ui
import qs.Commons as Commons
import QtQuick.Shapes
import "../lib/Model.js" as Model
import "../lib/I18n.js" as I18n

Column {
  id: root
  objectName: "vpnHero"
  property var service: null
  property int i18nRevision: service ? service.i18nRevision : 0
  property bool compact: false
  signal addServerRequested()
  signal addSubscriptionRequested()
  signal manageSubscriptionsRequested()
  signal connectRequested()
  signal autoConnectRequested()
  signal disconnectRequested()
  signal cancelRequested()
  function tr(key, args) {
    var _ = i18nRevision
    return root.service && typeof root.service.tr === "function" ? root.service.tr(key, args) : I18n.t(key, args)
  }
  readonly property bool motionEnabled: !Commons.Style.reduceMotion
  readonly property string strictKey: Model.strictStatusKey(service)
  readonly property bool stalled: !!service && !!service.transportStalled
  readonly property bool connected: !!service && service.isConnected && !stalled
  readonly property bool busy: !!service && (service.isConnecting || service.isDisconnecting || service.activeOperation === "connect" || service.activeOperation === "disconnect" || !!service.queuedConnection || !!service.selectingServer)
  readonly property bool unconfirmed: !!service && !!service.unconfirmedTunnel
  readonly property bool rechecking: unconfirmed && service.errorCode === "connection_lost"
  readonly property bool autoAvailable: !!service && !!service.capabilities && service.capabilities.serverAutoConnect === true && !service.superStrictMode && service.configMode !== "custom" && !missing && !initializing && !installAction
  readonly property bool checking: !!service && !!service.selectingServer && !service.isConnecting && !service.isDisconnecting
  readonly property bool switching: checking && !!service.activeProgress && service.activeProgress.stage === "auto_apply"
  readonly property bool autoFailed: !!service && service.lastErrorMethod === "servers.autoConnect" && !!service.lastError
  readonly property bool operationBusy: !!service && (service.busy || !!service.controlPending)
  readonly property bool recovering: !!service && service.lastErrorKey === "backend.retrying"
  readonly property bool initializing: Model.backendStarting(service)
  readonly property bool missing: !service || service.backendMissing || (service.state === "unavailable" && !initializing)
  readonly property bool installingBackend: !!service && service.backendInstallState === "installing"
  readonly property bool offerBackendInstall: !!service && service.backendInstallState === "missing" && !connected && !busy && !unconfirmed
  readonly property bool offerBackendUpdate: !!service && service.backendInstallState === "outdated" && !connected && !busy && !unconfirmed
  readonly property bool installAction: offerBackendInstall || installingBackend
  readonly property bool failed: !!service && (service.state === "error" || service.state === "conflict")
  readonly property bool canConnect: !!service && service.capabilities && service.capabilities.connect === true && !missing && !initializing && (service.configMode === "custom" ? !!service.activeServer : service.serversLoaded && service.servers.length > 0)
  readonly property bool needsSetup: !!service && !stalled && !unconfirmed && !installAction && service.serversLoaded && service.subscriptionsLoaded && !service.servers.length && !connected && !busy && !missing && !initializing && service.configMode !== "custom"
  readonly property bool emptyFeed: needsSetup && service.subscriptions.length > 0
  readonly property color stateColor: stalled ? Commons.Color.urgent : recovering ? Commons.Color.muted : connected ? Commons.Color.accent : busy ? Commons.Color.accent : failed || missing ? Commons.Color.urgent : Commons.Color.muted
  readonly property string availability: availabilityText()
  readonly property bool longError: availability.length > 180 || availability.indexOf("\n") !== -1
  function availabilityText() {
    var _ = root.i18nRevision
    if (root.stalled) return root.tr("home.stalledHint")
    if (root.rechecking) return root.tr("home.tunnelRunning")
    if (root.autoFailed && root.connected && root.service.lastErrorKey === "servers.noVerifiedServer") return root.tr("home.noSwitch")
    if (root.autoFailed) return root.service.lastErrorText || root.service.lastError
    if (root.connected) return ""
    if (root.installingBackend) return root.tr("backend.installing")
    if (root.service && !root.service.backendMissing && root.service.lastError && root.service.lastErrorMethod !== "routing.set")
      return root.service.lastErrorText || root.service.lastError
    if (root.busy || root.unconfirmed) return ""
    if (root.service && root.service.backendInstallError) return root.tr("backend.installFailed", [root.service.backendInstallError])
    if (root.service && root.service.backendInstallState === "approval_required" &&
        (root.service.backendMissing || root.service.installedBackendVersion))
      return root.tr("backend.approvalRequired")
    if (root.offerBackendInstall) return root.tr("backend.notInstalled") + "\n" + root.tr("backend.installPrompt")
    if (root.service && root.service.backendMissing) return root.tr("backend.notInstalled") + "\n" + root.tr("backend.installHint")
    if (!root.service) return root.tr("backend.statusUnavailable")
    if (root.initializing) return root.tr("backend.startingDetail")
    if (root.service.state === "unavailable")
      return root.service.helperPresent ? Model.unavailableText(root.service, ({t:root.tr})) : root.tr("backend.notRunning")
    if (!root.canConnect && !root.busy && !root.needsSetup) return Model.unavailableText(root.service, ({t:root.tr}))
    return ""
  }
  spacing: Commons.Style.space(6)
  Item {
    width: parent.width
    height: root.compact ? 0 : Commons.Style.space(108)
    visible: !root.compact
    Rectangle {
      id: emblem
      objectName: "vpnEmblem"
      anchors.horizontalCenter: parent.horizontalCenter
      width: Commons.Style.space(100); height: width; radius: width / 2
      color: root.connected ? Commons.Style.selectedAccentFill : root.busy ? Commons.Style.normalFill : (root.failed || root.missing) && !root.recovering ? Commons.Util.alpha(Commons.Color.urgent, Commons.Style.selectedFillAlpha) : "transparent"
      // The ring leaves a gap at the bottom for the state badge; theme popup
      // surfaces can be translucent, so covering the line is not enough.
      Shape {
        id: ring
        objectName: "vpnStateRing"
        anchors.centerIn: parent
        width: Commons.Style.space(84); height: width
        readonly property real radius: width / 2 - Commons.Style.space(3) / 2
        readonly property real gapHalfAngle: Math.asin(Math.min(1, (badge.width / 2 + Commons.Style.space(4)) / radius)) * 180 / Math.PI
        ShapePath {
          strokeColor: root.stateColor
          strokeWidth: Commons.Style.space(3)
          fillColor: "transparent"
          capStyle: ShapePath.RoundCap
          PathAngleArc { centerX: ring.width/2; centerY: ring.height/2; radiusX: ring.radius; radiusY: ring.radius; startAngle: 90 + ring.gapHalfAngle; sweepAngle: 360 - 2 * ring.gapHalfAngle }
        }
      }
      Shape {
        id: spinner
        objectName: "vpnConnectingArc"
        visible: root.busy && !root.stalled
        anchors.centerIn: parent
        width: Commons.Style.space(84); height: width
        ShapePath {
          strokeColor: Commons.Color.accent
          strokeWidth: Commons.Style.space(3)
          fillColor: "transparent"
          capStyle: ShapePath.RoundCap
          PathAngleArc { centerX: spinner.width/2; centerY: spinner.height/2; radiusX: spinner.width/2-1.5; radiusY: spinner.height/2-1.5; startAngle: -90; sweepAngle: 100 }
        }
        RotationAnimation on rotation { from: 0; to: 360; duration: 1100; loops: Animation.Infinite; running: spinner.visible && root.visible && root.motionEnabled }
      }
      Ui.BorderSurface {
        anchors.centerIn: parent
        width: Commons.Style.space(66); height: width; radius: width / 2
        color: Commons.Color.popups.background
        borderSpec: Commons.Border.controlSpec("normal", Commons.Color.popups.text, Commons.Color.accent)
        Image {
          objectName: "vpnHeroMascot"
          anchors.centerIn: parent
          width: Commons.Style.space(52); height: width
          source: Brand.mascot
          sourceSize: Qt.size(Math.ceil(width * Screen.devicePixelRatio), Math.ceil(height * Screen.devicePixelRatio))
          fillMode: Image.PreserveAspectFit
          smooth: true
          mipmap: true
          asynchronous: true
        }
      }
      Rectangle {
        id: badge
        objectName: "vpnStateBadge"
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: ring.bottom
        anchors.verticalCenterOffset: -Commons.Style.space(3) / 2
        width: Commons.Style.space(24); height: width; radius: width / 2
        color: root.connected || root.busy ? root.stateColor : Commons.Style.normalFill
        Text {
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: root.connected ? "\u{f0cc8}" : root.stalled || root.failed || root.missing ? "\u{f0ecd}" : "\u{f0499}"
          color: root.connected || root.busy ? Commons.Color.popups.background : Commons.Color.popups.text
          font.family: Commons.Style.font.family
          font.pixelSize: Commons.Style.font.heading
        }
      }
    }
  }
  Text {
    objectName: "vpnStateTitle"
    width: parent.width
    textFormat: Text.PlainText
    text: root.stalled ? root.tr("home.stalled") : root.initializing || root.recovering ? root.tr("backend.starting") : root.rechecking ? root.tr("home.unconfirmed") : root.checking && !root.connected ? root.tr("home.checkingServers") : root.failed ? root.tr("home.error") : root.strictKey ? root.tr("settings.superStrict") : root.needsSetup ? root.tr(root.emptyFeed ? "home.noServers" : "home.addConfig") : root.service && root.service.state === "disconnected" ? root.tr("home.disconnected") : root.tr("state." + (root.service ? root.service.state : "unavailable"))
    horizontalAlignment: Text.AlignHCenter
    wrapMode: Text.Wrap
    color: Commons.Color.popups.text
    font.family: Commons.Style.font.family
    font.pixelSize: Commons.Style.font.display
    font.weight: Font.DemiBold
  }
  Text {
    objectName: "vpnStateDetail"
    visible: text.length > 0
    width: parent.width
    textFormat: Text.PlainText
    text: {
      if (root.stalled) return root.availability
      if (root.switching) return root.tr("home.switchingServer")
      if (root.checking) return root.tr(root.connected ? "home.checkingServers" : "home.autoConnectHint")
      if (root.busy) return root.tr(root.service.isDisconnecting || root.service.activeOperation === "disconnect" ? "home.disconnecting" : "home.connecting")
      if (root.unconfirmed || root.autoFailed) return root.availability
      if (root.strictKey) return root.tr(root.strictKey)
      if (root.connected) return root.tr("home.active")
      if (root.needsSetup) return root.tr(root.emptyFeed ? "home.checkFeeds" : "home.addHint")
      if (root.longError) return root.tr("home.showError")
      return root.availability || (root.failed ? root.tr("error.generic") : "")
    }
    horizontalAlignment: Text.AlignHCenter
    wrapMode: Text.Wrap
    color: Commons.Color.popups.text
    font.family: Commons.Style.font.family
    font.pixelSize: Commons.Style.font.body
    lineHeight: 1.3
  }
  Item { visible: !root.stalled; width: 1; height: Commons.Style.space(6) }
  Grid {
    id: actions
    visible: !root.needsSetup && !root.stalled
    width: parent.width
    spacing: Commons.Style.space(8)
    columns: root.autoAvailable && manual.implicitWidth + automatic.implicitWidth + spacing <= width ? 2 : 1
    Button {
      id: manual
      objectName: "vpnConnect"
      width: actions.columns === 1 ? actions.width : Math.min(actions.width - actions.spacing - automatic.implicitWidth, Math.max(implicitWidth, Math.floor((actions.width - actions.spacing) / 2)))
      implicitHeight: Commons.Style.space(48)
      fontSize: root.autoAvailable ? Commons.Style.font.body : Commons.Style.font.title
      icon: root.installAction ? "\u{f01da}" : "⏻"
      text: root.installingBackend ? root.tr("home.wait") : root.offerBackendInstall ? root.tr("action.installBackend") : root.busy ? root.tr("home.wait") : root.connected || root.unconfirmed ? root.tr("action.disconnect") : root.tr("action.connect")
      variant: root.busy || root.installingBackend ? "normal" : root.connected || root.unconfirmed ? "danger" : "solid"
      enabled: !root.stalled && (root.installAction ? !root.installingBackend && !root.operationBusy : !root.busy && !root.operationBusy && (root.connected || root.unconfirmed || root.canConnect) && !root.needsSetup)
      onClicked: {
        if (root.offerBackendInstall) root.service.installBundledBackend()
        else if (root.connected || root.unconfirmed) root.disconnectRequested()
        else root.connectRequested()
      }
    }
    Button {
      id: automatic
      objectName: "vpnHomeAutoConnect"
      visible: root.autoAvailable
      width: actions.columns === 1 ? actions.width : actions.width - actions.spacing - manual.width
      implicitHeight: Commons.Style.space(48)
      text: root.tr("servers.autoSelect")
      tooltipText: root.tr(root.connected ? "home.autoSwitchHint" : "home.autoConnectHint")
      enabled: visible && !root.busy && !root.operationBusy && !root.unconfirmed && !root.service.transportStalled && (root.connected || root.service.capabilities.connect === true)
      onClicked: root.autoConnectRequested()
    }
  }
  Grid {
    id: setup
    visible: root.needsSetup
    width: parent.width
    spacing: Commons.Style.space(8)
    columns: 2 * Math.max(addServer.implicitWidth, addSubscription.implicitWidth) + spacing <= width ? 2 : 1
    Button {
      id: addServer
      objectName: "vpnSetupServer"
      width: setup.columns === 1 ? setup.width : (setup.width - setup.spacing) / 2
      implicitHeight: Commons.Style.space(48)
      text: root.tr("firstRun.addServer")
      variant: root.emptyFeed ? "normal" : "solid"
      onClicked: root.addServerRequested()
    }
    Button {
      id: addSubscription
      objectName: "vpnSetupSubscription"
      width: addServer.width
      implicitHeight: addServer.implicitHeight
      variant: root.emptyFeed ? "solid" : "normal"
      text: root.tr(root.emptyFeed ? "home.manageFeeds" : "firstRun.addSubscription")
      onClicked: {
        if (root.emptyFeed) root.manageSubscriptionsRequested()
        else root.addSubscriptionRequested()
      }
    }
  }
  Button {
    objectName: "vpnUpdateBackend"
    visible: !root.stalled && root.offerBackendUpdate
    enabled: visible && !root.operationBusy
    anchors.horizontalCenter: parent.horizontalCenter
    icon: "\u{f01da}" // md-download
    text: root.tr("action.updateBackend")
    variant: "subtle"
    onClicked: root.service.installBundledBackend()
  }
  Button {
    objectName: "vpnCancelOperation"
    visible: !root.stalled && root.busy && !!root.service && (root.service.isConnecting || !!root.service.activeOperation || !!root.service.queuedConnection)
    anchors.horizontalCenter: parent.horizontalCenter
    text: root.tr("action.cancel")
    variant: "subtle"
    onClicked: root.cancelRequested()
  }
}
