pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui as Ui
import "ui" as VpnUi
import "lib/Model.js" as Model
import "lib/I18n.js" as I18n

Ui.Panel {
  id: root

  moduleName: "io.github.pavellizunov.vpnrouter"
  ipcTarget: "io.github.pavellizunov.vpnrouter"
  manageIpc: false

  property var anchorItem: null
  property var hostWidget: null
  property var service: null

  property int i18nRevision: service ? service.i18nRevision : localI18nRevision
  property int localI18nRevision: 0

  function tr(key, args) {
    var _ = i18nRevision
    return root.service && typeof root.service.tr === "function" ? root.service.tr(key, args) : I18n.t(key, args)
  }

  // User configuration and display mode
  readonly property string configuredMode: setting("mode", "simple") === "advanced" ? "advanced" : "simple"
  property string mode: root.configuredMode
  onConfiguredModeChanged: root.mode = root.configuredMode
  readonly property bool showLatency: setting("showLatency", true) !== false
  property string currentTab: "servers"
  property bool _deferredPanelData: false

  onCurrentTabChanged: if (actionReview && actionReview.visible) actionReview.close()

  onOpenedChanged: {
    if (opened) {
      if (service) service.checkBundledBackend()
      // A fresh open shows the connection status, not the last scroll position.
      if (mode === "simple") {
        flickableContent.contentY = 0
        homeDetailsViewport.contentY = 0
      }
      if (service && service.selectingServer) {
        root._deferredPanelData = true
      } else if (service) {
        service.refreshSnapshot(function() { if (root && root.opened) root.refreshPanelData() })
      }
    }
  }

  Timer {
    interval: 2000
    repeat: true
    running: root.opened && !!root.service && root.service.isConnected && !root.service.transportStalled && !root.service.busy
    onTriggered: if (root.service && !root.service.activeRequestId) root.service.refreshSnapshot()
  }

  function refreshPanelData() {
    if (!root.service) return
    // A service-owned operation can outlive the former controller. Its ordinary
    // slot is still busy, so keep these reads until it finishes.
    if (root.service.busy) {
      root._deferredPanelData = true
      return
    }
    root._deferredPanelData = false
    root.service.listSubscriptions(0, 100)
    if (root.mode !== "advanced" || root.currentTab !== "apps") root.service.getApps()
    if (root.mode === "advanced") root.refreshTab(root.currentTab)
    else root.service.listServers(0, 100)
  }

  Connections {
    target: root.service
    function onRevisionChanged() {
      if (!root.opened || !root.service.snapshotLoaded) return
      Qt.callLater(root.reloadVisibleApps)
    }
    function onBackendReady() { if (root.opened) root.refreshPanelData() }
    function onBusyChanged() {
      if (root.opened && root._deferredPanelData && root.service && !root.service.busy && !root.service.selectingServer)
        root.refreshPanelData()
    }
    function onSelectingServerChanged() {
      if (root.opened && root._deferredPanelData && root.service && !root.service.busy && !root.service.selectingServer)
        root.refreshPanelData()
    }
  }

  function reloadVisibleApps() {
    // apps.set performs its own readback even when a state event announcing
    // the new revision arrives before the write acknowledgement.
    if (!root.opened || !root.service || !root.service.snapshotLoaded || root.service.busy ||
        root.service.transportStalled || root.service.appsLoaded || root.service.appsRead || root.service.confirmingApps ||
        (root.mode === "advanced" && root.currentTab !== "apps")) return
    root.service.getApps()
  }

  function switchPanel(direction) {
    if (root.bar && typeof root.bar.switchPanelFrom === "function")
      return root.bar.switchPanelFrom(root.hostWidget || root, direction)
    return false
  }

  function refreshTab(tabId) {
    if (!service) return
    switch (tabId) {
      case "servers":
        service.listServers(0, 100)
        service.listSubscriptions(0, 100)
        break
      case "subscriptions":
        service.listSubscriptions(0, 100)
        break
      case "free":
        service.listFree(0, 100)
        break
      case "apps":
        service.getApps()
        break
      case "profiles":
        service.listProfiles()
        break
      case "rules":
        service.getRules()
        break
      case "custom":
        service.listCustom()
        break
      case "settings":
        service.getSettings()
        break
      case "diagnostics":
        service.checkDiagnostics()
        break
    }
  }

  function setDisplayMode(nextMode, keepTop) {
    root.mode = nextMode
    flickableContent.contentY = 0
    Qt.callLater(function() {
      // Refresh the positioner extent before focus restoration clamps scrolling.
      mainColumn.forceLayout()
      if (nextMode === "advanced") backButton.forceActiveFocus()
      else if (!keepTop) homeNavigation.restoreFocus(root.currentTab)
      else {
        keyCatcher.forceActiveFocus()
        homeDetailsViewport.contentY = 0
      }
    })
    if (nextMode === "advanced") {
      refreshTab(currentTab)
    } else if (root.service) {
      root.reloadVisibleApps()
      root.service.listServers(0, 100)
    }
  }

  function openSection(tabId) {
    root.currentTab = tabId
    root.setDisplayMode("advanced")
  }

  function navigate(page, form) {
    if (page === "home") root.setDisplayMode("simple", true)
    else root.openSection(page)
    if (page === "subscriptions" && form === "add") root.openSubscriptionForm()
    if (page === "servers" && form === "import") serversLoader.item.openImportForm()
  }

  function openSubscriptionForm() {
    root.currentTab = "subscriptions"
    root.setDisplayMode("advanced")
    flickableContent.contentY = 0
    subscriptionsLoader.item.openForm()
  }

  function toggleLocale() {
    if (!service) return
    // Cycle back to the shell language after the two explicit overrides.
    var next = service.locale === "auto" ? "en" : service.locale === "en" ? "ru" : "auto"
    service.setLocale(next)
    if (hostWidget && typeof hostWidget.updateSetting === "function")
      hostWidget.updateSetting("locale", next)
  }

  readonly property var selectedServer: {
    if (!service) return null
    for (var server of service.servers) if (server.selected) return server
    return null
  }

  Ui.KeyboardPanel {
    id: panel
    anchorItem: root.anchorItem
    owner: root.hostWidget || root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(440))
    contentHeight: panel.fittedContentHeight(Style.space(740), Style.space(764))

    FocusScope {
      id: keyCatcher
      anchors.fill: parent
      focus: true
      Keys.onEscapePressed: root.close()
      VpnUi.ActionReview {
        id: actionReview
        parent: keyCatcher
        service: root.service
        available: root.opened && root.mode === "advanced"
        fallback: backButton
      }
      Rectangle { anchors.fill: parent; color: Commons.Color.popups.background; radius: Commons.Style.cornerRadius }
      VpnUi.Header {
        id: header
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
        service: root.service
        i18nRevision: root.i18nRevision
        onLocaleToggled: root.toggleLocale()
        onCloseRequested: root.close()
      }
      Item {
        id: sectionHeader
        objectName: "vpnSectionHeader"
        visible: root.mode === "advanced"
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: header.bottom
        height: visible ? Commons.Style.space(56) : 0
        VpnUi.Button {
          id: backButton
          objectName: "vpnBack"
          x: Commons.Style.space(12)
          anchors.verticalCenter: parent.verticalCenter
          icon: "󰁍"
          accessibleLabel: root.tr("home.back")
          tooltipText: accessibleLabel
          implicitWidth: Commons.Style.space(36)
          variant: "subtle"
          onClicked: root.setDisplayMode("simple")
        }
        Text {
          anchors.left: backButton.right; anchors.leftMargin: Commons.Style.space(8)
          anchors.right: parent.right; anchors.rightMargin: Commons.Style.space(16)
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: root.tr("nav." + root.currentTab)
          elide: Text.ElideRight
          color: Commons.Color.popups.text
          font.family: Commons.Style.font.family
          font.pixelSize: Commons.Style.font.heading
          font.weight: Font.DemiBold
        }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Commons.Style.normalBorderColor }
      }
      Flickable {
        id: flickableContent
        objectName: "vpnContentViewport"
        anchors.left: parent.left; anchors.right: parent.right
        anchors.top: sectionHeader.bottom; anchors.bottom: settingsActions.top
        contentWidth: width
        contentHeight: root.mode === "simple" || root.currentTab === "servers" ? height : mainColumn.implicitHeight + Commons.Style.space(32)
        interactive: root.mode !== "simple" && root.currentTab !== "servers"
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        Column {
          id: mainColumn
          x: Commons.Style.space(16); y: Commons.Style.space(16)
          width: flickableContent.width - Commons.Style.space(32)
          spacing: Commons.Style.space(14)
          Column {
            id: homeColumn
            visible: root.mode === "simple"
            width: parent.width
            height: flickableContent.height - Commons.Style.space(32)
            readonly property bool roomy: flickableContent.height >= Commons.Style.space(655)
            spacing: Commons.Style.space(roomy ? 14 : 8)
            VpnUi.HeroCard {
              id: hero
              // Reserve the menu's last row when routing labels wrap and the
              // connected session adds its timer/traffic line.
              compact: flickableContent.height < Commons.Style.space(740)
              width: parent.width
              service: root.service
              i18nRevision: root.i18nRevision
              onAddServerRequested: root.navigate("servers", "import")
              onAddSubscriptionRequested: root.openSubscriptionForm()
              onConnectRequested: if (root.service) root.service.connect()
              onManageSubscriptionsRequested: root.openSection("subscriptions")
              onAutoConnectRequested: if (root.service) root.service.autoConnect()
              onDisconnectRequested: if (root.service) root.service.disconnect()
              onCancelRequested: if (root.service) root.service.cancel()
            }
            VpnUi.SessionStatus {
              width: parent.width
              service: root.service
              active: root.opened
            }
            Ui.BorderSurface {
              width: parent.width
              visible: !hero.needsSetup && !hero.stalled || !hero.compact
              implicitHeight: connectionColumn.implicitHeight
              color: Commons.Color.popups.background
              radius: Commons.Style.cornerRadius
              borderSpec: Commons.Border.controlSpec("normal", Commons.Color.popups.text, Commons.Color.accent)
              Column {
                id: connectionColumn
                width: parent.width
                Item {
                  visible: !hero.needsSetup && !hero.stalled
                  width: parent.width; height: Commons.Style.space(64)
                  Rectangle {
                    x: Commons.Style.space(16); anchors.verticalCenter: parent.verticalCenter
                    width: Commons.Style.space(40); height: width; radius: Commons.Style.cornerRadius
                    color: Commons.Style.normalFill
                    Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "󰒋"; color: Commons.Color.accent; font.family: Commons.Style.font.family; font.pixelSize: Commons.Style.font.display }
                  }
                  Column {
                    x: Commons.Style.space(68); anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(0, changeServer.x-x-Commons.Style.space(8))
                    spacing: Commons.Style.space(3)
                    Text {
                      id: homeServerName
                      objectName: "vpnHomeServerName"
                      width: parent.width
                      textFormat: Text.PlainText
                      text: {
                        var active = root.service && root.service.activeServer ? Model.displayLabel(root.service.activeServer, "servers.unnamed", ({ t: root.tr })) : ""
                        if (root.service && root.service.configMode === "custom") return active || root.tr("simple.noActiveServer")
                        if (hero.connected && active) return active
                        return root.selectedServer ? Model.displayLabel(root.selectedServer.name, "servers.unnamed", ({ t: root.tr })) : active || root.tr("simple.noActiveServer")
                      }
                      color: Commons.Color.popups.text
                      font.family: Commons.Style.font.family; font.pixelSize: Commons.Style.font.body; font.weight: Font.DemiBold
                      elide: Text.ElideMiddle
                    }
                    Text {
                      width: parent.width
                      textFormat: Text.PlainText
                      text: root.tr(root.service && root.service.configMode === "custom" ? "home.custom" : root.selectedServer && root.selectedServer.source === "subscription" ? "home.subscription" : "home.serverLink")
                      color: Commons.Color.popups.text
                      font.family: Commons.Style.font.family; font.pixelSize: Commons.Style.font.bodySmall
                      elide: Text.ElideRight
                    }
                  }
                  VpnUi.Button {
                    id: changeServer
                    objectName: "vpnChangeServer"
                    anchors.right: parent.right; anchors.rightMargin: Commons.Style.space(14)
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.tr("home.change")
                    tooltipText: homeServerName.truncated ? homeServerName.text : ""
                    accessibleLabel: text + " · " + homeServerName.text
                    fontSize: Commons.Style.font.bodySmall
                    implicitWidth: Math.max(Commons.Style.space(80), contentWidthHint.implicitWidth+Commons.Style.space(24))
                    onClicked: root.openSection(root.service && root.service.configMode === "custom" ? "custom" : "servers")
                    Text { id: contentWidthHint; visible: false; text: changeServer.text; font.family: Commons.Style.font.family; font.pixelSize: changeServer.fontSize }
                  }
                }
                Rectangle {
                  visible: !hero.needsSetup && !hero.stalled && !hero.compact
                  width: parent.width; height: 1; color: Commons.Style.normalBorderColor
                }
                Item {
                  width: parent.width
                  visible: !hero.compact
                  height: visible ? summary.implicitHeight + Commons.Style.space(30) : 0
                  VpnUi.RoutingSummary {
                    id: summary
                    x: Commons.Style.space(16); y: Commons.Style.space(14)
                    width: parent.width - Commons.Style.space(32)
                    service: root.service
                    i18nRevision: root.i18nRevision
                  }
                }
              }
            }
            Flickable {
              id: homeDetailsViewport
              objectName: "vpnHomeNavigationViewport"
              width: parent.width
              height: Math.max(Commons.Style.space(36), homeColumn.height - y)
              clip: true
              contentWidth: width
              contentHeight: navigationContent.implicitHeight
              boundsBehavior: Flickable.StopAtBounds
              ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
              Column {
                id: navigationContent
                width: parent.width
                spacing: Commons.Style.space(12)
                VpnUi.Notice {
                  objectName: "vpnHomeErrorDetails"
                  width: parent.width
                  service: root.service
                  text: hero.longError ? hero.availability : ""
                  autoExpand: !!root.service && root.service.unavailableReasonCode === "runtime-capabilities"
                  error: true
                  detailsOnly: true
                }
                VpnUi.Notice {
                  objectName: "vpnTransportNotice"
                  width: mainColumn.width
                  text: hero.stalled ? root.tr("home.recoverySteps") : ""
                  detailsOnly: true
                  showDetailsLabel: root.tr("home.showRecovery")
                  hideDetailsLabel: root.tr("home.hideRecovery")
                }
                VpnUi.Navigation {
                  id: homeNavigation
                  objectName: "vpnHomeNavigation"
                  rowHeight: Commons.Style.space(homeColumn.roomy && hero.compact ? 48 : 36)
                  width: parent.width
                  service: root.service
                  i18nRevision: root.i18nRevision
                  onTabSelected: function(tabId) { root.openSection(tabId) }
                }
                VpnUi.RoutingSummary {
                  visible: hero.compact
                  width: parent.width
                  service: root.service
                  i18nRevision: root.i18nRevision
                }
              }
            }
          }
          Column {
            visible: root.mode === "advanced"
            width: parent.width
            spacing: Commons.Style.space(12)
            VpnUi.Notice {
              width: parent.width
              text: root.currentTab !== "servers" && root.service ? root.service.lastErrorText : ""
              error: true
              dismissLabel: root.tr("action.dismiss")
              onDismissed: if (root.service) root.service.clearLastError()
            }
            Loader {
              id: serversLoader
              objectName: "vpnSectionLoader-servers"
              property bool visited: false
              visible: root.mode === "advanced" && root.currentTab === "servers"
              active: visible || visited
              width: parent.width
              onLoaded: visited = true
              sourceComponent: VpnUi.ServersView {
                review: actionReview
                availableHeight: flickableContent.height - Commons.Style.space(32)
                showLatency: root.showLatency
                onAddSubscriptionRequested: root.openSubscriptionForm()
                service: root.service
                i18nRevision: root.i18nRevision
              }
            }
            Loader {
              id: subscriptionsLoader
              objectName: "vpnSectionLoader-subscriptions"
              property bool visited: false
              visible: root.mode === "advanced" && root.currentTab === "subscriptions"
              active: visible || visited
              width: parent.width
              onLoaded: visited = true
              sourceComponent: VpnUi.SubscriptionsView {
                review: actionReview
                service: root.service
                i18nRevision: root.i18nRevision
              }
            }
            Loader {
              id: freeLoader
              objectName: "vpnSectionLoader-free"
              property bool visited: false
              visible: root.mode === "advanced" && root.currentTab === "free"
              active: visible || visited
              width: parent.width
              onLoaded: visited = true
              sourceComponent: VpnUi.FreePoolView {
                review: actionReview
                showLatency: root.showLatency
                service: root.service
                i18nRevision: root.i18nRevision
              }
            }
            Loader {
              id: appsLoader
              objectName: "vpnSectionLoader-apps"
              property bool visited: false
              visible: root.mode === "advanced" && root.currentTab === "apps"
              active: visible || visited
              width: parent.width
              onLoaded: visited = true
              sourceComponent: VpnUi.AppsView {
                viewport: flickableContent
                appLibrary: root.hostWidget && root.hostWidget.effectiveShell ? root.hostWidget.effectiveShell.appLibrary : null
                service: root.service
                i18nRevision: root.i18nRevision
              }
            }
            Loader {
              id: profilesLoader
              objectName: "vpnSectionLoader-profiles"
              property bool visited: false
              visible: root.mode === "advanced" && root.currentTab === "profiles"
              active: visible || visited
              width: parent.width
              onLoaded: visited = true
              sourceComponent: VpnUi.ProfilesView {
                service: root.service
                i18nRevision: root.i18nRevision
              }
            }
            Loader {
              id: rulesLoader
              objectName: "vpnSectionLoader-rules"
              property bool visited: false
              visible: root.mode === "advanced" && root.currentTab === "rules"
              active: visible || visited
              width: parent.width
              onLoaded: visited = true
              sourceComponent: VpnUi.RulesView {
                service: root.service
                i18nRevision: root.i18nRevision
              }
            }
            Loader {
              id: customLoader
              objectName: "vpnSectionLoader-custom"
              property bool visited: false
              visible: root.mode === "advanced" && root.currentTab === "custom"
              active: visible || visited
              width: parent.width
              onLoaded: visited = true
              sourceComponent: VpnUi.CustomConfigView {
                review: actionReview
                service: root.service
                i18nRevision: root.i18nRevision
              }
            }
            Loader {
              id: settingsLoader
              objectName: "vpnSectionLoader-settings"
              property bool visited: false
              visible: root.mode === "advanced" && root.currentTab === "settings"
              active: visible || visited
              width: parent.width
              onLoaded: visited = true
              sourceComponent: VpnUi.SettingsView {
                actionHost: settingsActions
                service: root.service
                i18nRevision: root.i18nRevision
              }
            }
            Loader {
              id: diagnosticsLoader
              objectName: "vpnSectionLoader-diagnostics"
              property bool visited: false
              visible: root.mode === "advanced" && root.currentTab === "diagnostics"
              active: visible || visited
              width: parent.width
              onLoaded: visited = true
              sourceComponent: VpnUi.DiagnosticsView {
                onAddServerRequested: root.navigate("servers", "import")
                onAddSubscriptionRequested: root.openSubscriptionForm()
                service: root.service
                i18nRevision: root.i18nRevision
              }
            }
          }
        }
      }
      // The scrolling page ends above the controls, including when a translation wraps.
      Item {
        id: settingsActions
        objectName: "vpnSettingsDock"
        visible: settingsLoader.visible && settingsLoader.status === Loader.Ready
        height: visible && settingsLoader.item ? settingsLoader.item.actionHeight + Commons.Style.space(12) : 0
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        anchors.leftMargin: Commons.Style.space(16)
        anchors.rightMargin: Commons.Style.space(16)
      }
    }
  }
}
