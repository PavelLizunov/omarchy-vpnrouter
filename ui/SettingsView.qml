import QtQuick
import QtQuick.Window
import qs.Ui as Ui
import qs.Commons as Commons
import "../lib/Model.js" as Model
import "../lib/I18n.js" as I18n

Item {
  id: root
  objectName: "vpnSettingsView"

  property var service: null
  property int i18nRevision: service ? service.i18nRevision : 0
  property string saveNotice: ""
  property bool noticeError: false
  property bool pending: false
  property string sourceKey: ""
  property string originalDraft: ""
  readonly property bool dirty: originalDraft !== "" && originalDraft !== draftKey()
  readonly property bool changedElsewhere: !!(sourceKey && service && service.settingsData &&
      sourceKey !== settingsKey(service.settingsData))
  readonly property bool canWrite: canEdit && !changedElsewhere && !service.transportStalled

  function settingsKey(data) {
    // Unrelated changes also advance the global revision.
    return JSON.stringify([data.mtu, data.ipv6Enabled, data.superStrictMode, data.strictRoute,
      data.strictDns, data.bypassRussianTraffic, data.blockAds, data.dnsLeakLockdown,
      data.dnsMode, data.dnsModeOverride, data.routeExcludeAddress])
  }

  function draftKey() {
    return JSON.stringify([mtuInput.text, root.ipv6Val, root.superStrictVal, root.strictRouteVal,
      root.strictDnsChange, root.bypassRuVal, root.blockAdsVal, root.dnsLeakVal, cidrEdit.text])
  }

  function clearResult() {
    if (!root.pending && root.saveNotice) root.saveNotice = ""
  }

  onDirtyChanged: if (dirty) clearResult()
  Component.onCompleted: resetDraft()
  readonly property bool reading: !!(service && service.settingsRead)
  readonly property bool canEdit: !!(service && service.hasCurrentSettings() && !pending)
  readonly property var viewport: {
    var owner = parent
    while (owner && owner.objectName !== "vpnContentViewport") owner = owner.parent
    return owner
  }
  readonly property real viewportOffset: {
    if (!root.viewport) return 0
    var offset = 0, item = root
    while (item && item !== root.viewport.contentItem) { offset += item.y; item = item.parent }
    return offset
  }

  readonly property var focusedControl: root.Window.window ? root.Window.window.activeFocusItem : null
  onFocusedControlChanged: Qt.callLater(revealFocusedControl)
  function revealFocusedControl() {
    var item = root.focusedControl, control = item
    while (item && item !== column && item !== root) {
      if (item.activeFocusOnTab) control = item
      item = item.parent
    }
    if (item !== column || !control) return
    Qt.callLater(function() {
      if (!control || !control.activeFocus || !root.visible || !root.viewport) return
      var point = control.mapToItem(root.viewport.contentItem, 0, 0)
      var bottom = root.viewport.contentY + root.viewport.height - actionBar.height
      if (point.y < root.viewport.contentY) root.viewport.contentY = Math.max(0, point.y)
      else if (point.y + control.height > bottom)
        root.viewport.contentY = Math.min(Math.max(0, root.viewport.contentHeight - root.viewport.height), point.y + control.height + actionBar.height - root.viewport.height)
    })
  }

  function tr(key, args) {
    var _ = i18nRevision
    return root.service && typeof root.service.tr === "function" ? root.service.tr(key, args) : I18n.t(key, args)
  }

  // Local draft values
  property int mtuVal: (service && service.settingsData) ? service.settingsData.mtu : 1420
  property bool ipv6Val: (service && service.settingsData) ? service.settingsData.ipv6Enabled : false
  property bool superStrictVal: savedSuperStrict
  readonly property bool savedSuperStrict: !!(service && service.settingsData && service.settingsData.superStrictMode === true)
  readonly property bool hasSuperStrictCap: !!(service && service.capabilities && service.capabilities.superStrict === true)
  readonly property string superStrictDescription: {
    var hint = root.tr("settings.superStrictHint")
    if (!root.hasSuperStrictCap && !root.savedSuperStrict) return root.tr("settings.superStrictUnsupported")
    if (!root.savedSuperStrict) return hint
    var state = service ? service.superStrictState : "unverified"
    if (state === "protected" && service.state === "connected" && root.hasSuperStrictCap)
      return root.tr("settings.superStrictProtected") + "\n" + hint
    if (state === "network_blocked") return root.tr("settings.superStrictBlocked") + "\n" + hint
    return root.tr("settings.superStrictUnverified") + "\n" + hint
  }
  property bool strictRouteVal: (service && service.settingsData) ? service.settingsData.strictRoute : false
  // A missing draft means "keep the backend value", including when enabled.
  property var strictDnsChange: null
  readonly property bool strictDnsVal: root.strictDnsChange !== null ? root.strictDnsChange
    : !!(service && service.settingsData && service.settingsData.strictDns)
  property var dnsModeVal: savedDnsMode()
  readonly property string dnsModeText: root.tr(root.dnsModeVal === null ? "settings.dnsMode.resetDefault"
    : ({vpn_only: "settings.dnsMode.vpnOnly", smart: "settings.dnsMode.smart", direct: "settings.dnsMode.direct", custom: "settings.dnsMode.custom"})[root.dnsModeVal] || "protocol.unknown")

  function savedDnsMode() {
    var data = service ? service.settingsData : null
    if (!data) return "vpn_only"
    if (data.dnsModeOverride !== undefined && data.dnsModeOverride !== null) return data.dnsModeOverride
    return data.dnsMode !== undefined ? data.dnsMode : "vpn_only"
  }
  property bool bypassRuVal: (service && service.settingsData) ? service.settingsData.bypassRussianTraffic : true
  property bool blockAdsVal: (service && service.settingsData) ? service.settingsData.blockAds : false
  property bool dnsLeakVal: (service && service.settingsData) ? service.settingsData.dnsLeakLockdown : false
  property string cidrsVal: (service && service.settingsData && service.settingsData.routeExcludeAddress)
    ? Model.formatCidrList(service.settingsData.routeExcludeAddress) : ""

  readonly property bool isCustomMode: {
    if (service && service.configMode === "custom") return true
    if (service && service.settingsData && service.settingsData.dnsMode === "custom") return true
    if (dnsModeVal === "custom") return true
    return false
  }

  readonly property bool hasDnsLockdownCap: !!(service && service.capabilities && service.capabilities.dnsLockdown === true)

  readonly property string dnsExplanationText: {
    if (root.superStrictVal) return root.tr("settings.superStrictDns")
    // Explain the editable draft, not saved backend prose or live DNS state.
    var isFull = !!(service && service.routingMode === "full")
    if (root.isCustomMode) {
      if (root.strictDnsVal) return root.tr("settings.dnsMode.forcedCustomStrictDns")
      if (isFull) return root.tr("settings.dnsMode.forcedCustomFull")
      return root.tr("settings.dnsMode.customConfig")
    }
    if (root.strictDnsVal) return root.tr("settings.dnsMode.forcedStrictDns")
    if (isFull) return root.tr("settings.dnsMode.forcedFull")
    if (root.dnsModeVal === "vpn_only") return root.tr("settings.dnsMode.vpnOnlyDesc")
    if (root.dnsModeVal === "smart") return root.tr("settings.dnsMode.smartDesc")
    if (root.dnsModeVal === "direct") return root.tr("settings.dnsMode.directDesc")
    if (root.dnsModeVal === null) return root.tr("settings.dnsMode.profileDefaultDesc")
    return ""
  }

  function buildSettingsPayload() {
    var rawCidr = (typeof cidrEdit !== "undefined" && cidrEdit) ? cidrEdit.text : root.cidrsVal
    var cidrArray = rawCidr.split(/[\n,]+/).map(function(s) { return s.trim() }).filter(function(s) { return s.length > 0 })
    var payload = {
      mtu: Model.validateMtu(root.mtuVal),
      ipv6Enabled: root.ipv6Val,
      strictRoute: root.strictRouteVal,
      bypassRussianTraffic: root.bypassRuVal,
      blockAds: root.blockAdsVal,
      routeExcludeAddress: cidrArray
    }
    if (typeof root.strictDnsChange === "boolean" && !root.superStrictVal &&
        root.service && root.service.settingsData && root.strictDnsChange !== root.service.settingsData.strictDns)
      payload.strictDns = root.strictDnsChange
    // Omit unavailable protection rather than resubmitting an unsupported true
    // value or silently disabling an existing safety preference.
    if (root.superStrictVal !== root.savedSuperStrict && (root.hasSuperStrictCap || root.savedSuperStrict))
      payload.superStrictMode = root.superStrictVal
    if (root.hasDnsLockdownCap) payload.dnsLeakLockdown = root.dnsLeakVal
    // dnsMode is profile data on current Core. Sending it makes settings.set fail.
    return payload
  }

  function resetDraft() {
    var data = root.service ? root.service.settingsData : null
    if (!data) return
    root.mtuVal = data.mtu
    mtuInput.text = String(data.mtu)
    root.ipv6Val = data.ipv6Enabled
    root.superStrictVal = data.superStrictMode === true
    root.strictRouteVal = data.strictRoute
    root.strictDnsChange = null
    root.bypassRuVal = data.bypassRussianTraffic
    root.blockAdsVal = data.blockAds
    root.dnsLeakVal = data.dnsLeakLockdown
    root.dnsModeVal = root.savedDnsMode()
    root.cidrsVal = Model.formatCidrList(data.routeExcludeAddress)
    cidrEdit.text = root.cidrsVal
    root.sourceKey = root.settingsKey(data)
    root.originalDraft = root.draftKey()
  }

  Connections {
    target: root.service
    function onSettingsDataChanged() {
      if (!root.service || !root.service.settingsData || root.pending || root.dirty) return
      root.resetDraft()
      root.saveNotice = ""
      root.noticeError = false
    }
  }

  function submit() {
    if (!root.canEdit || root.changedElsewhere || root.service.transportStalled) return
    var mtu = Number(mtuInput.text)
    if (!/^\d+$/.test(mtuInput.text) || mtu < 576 || mtu > 9000) {
      root.noticeError = true; root.saveNotice = "settings.invalidMtu"; return
    }
    root.mtuVal = mtu
    root.pending = true; root.noticeError = false; root.saveNotice = "operation.pending"
    root.service.setSettings(root.buildSettingsPayload(), function() {
      root.resetDraft()
      root.pending = false; root.saveNotice = "settings.saved"
    }, function(err) {
      root.pending = false; root.noticeError = true
      root.saveNotice = err && err.code === "invalid_argument" ? "settings.invalid"
        : err && err.code === "conflict" ? "error.conflict" : "form.failed"
    })
  }

  implicitWidth: parent ? parent.width : Commons.Style.space(480)
  implicitHeight: column.implicitHeight + actionBar.height + Commons.Style.space(12)

  Column {
    id: column
    width: parent.width
    spacing: Commons.Style.space(12)

    Notice {
      id: feedback
      width: parent.width
      text: root.changedElsewhere ? root.tr("settings.draftChanged") : root.saveNotice && root.saveNotice !== "settings.invalidMtu" ? root.tr(root.saveNotice) : ""
      error: root.noticeError
      dismissLabel: root.tr("action.dismiss")
      dismissible: !root.pending && !root.changedElsewhere
      onDismissed: root.saveNotice = ""
    }

    Text {
      visible: !root.pending && !root.canEdit && !root.saveNotice
      width: parent.width
      textFormat: Text.PlainText
      wrapMode: Text.WordWrap
      text: root.reading || (root.service && root.service.settingsSaving) ? root.tr("list.loading")
        : root.service && root.service.lastErrorMethod === "settings.get" ? root.service.lastErrorText : root.tr("error.conflict")
      color: Commons.Color.popups.text
      font.family: Commons.Style.font.family
      font.pixelSize: Commons.Style.font.bodySmall
    }

    // Network & Engine Settings Card
    Ui.BorderSurface {
      visible: root.canEdit || root.pending || root.dirty
      width: parent.width
      height: settingsGrid.implicitHeight + Commons.Style.space(24)
      radius: Commons.Style.cornerRadius
      color: Commons.Style.normalFill
      borderSpec: Commons.Border.controlSpec("normal", Commons.Color.popups.text, Commons.Color.accent)

      Column {
        id: settingsGrid
        enabled: root.canEdit
        anchors.fill: parent
        anchors.margins: Commons.Style.space(12)
        spacing: Commons.Style.space(10)

        // MTU field
        Row {
          spacing: Commons.Style.space(12)

          Text {
            textFormat: Text.PlainText
            width: Math.max(0, settingsGrid.width - mtuInput.width - parent.spacing)
            wrapMode: Text.WordWrap
            text: root.tr("settings.mtu")
            color: Commons.Color.popups.text
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
            anchors.verticalCenter: parent.verticalCenter
          }

          TextField {
            id: mtuInput
            width: Commons.Style.space(100)
            text: String(root.mtuVal)
            accessibleLabel: root.tr("settings.mtu")
            placeholderText: "1420"
            onTextChanged: root.clearResult()
            onAccepted: root.submit()
          }
        }

        Notice {
          id: mtuError
          width: parent.width
          text: root.saveNotice === "settings.invalidMtu" && !root.changedElsewhere ? root.tr("settings.invalidMtu") : ""
          error: true
          errorField: mtuInput
          dismissLabel: root.tr("action.dismiss")
          dismissible: !root.pending && !root.changedElsewhere
          onDismissed: root.saveNotice = ""
        }

        // Toggles
        Toggle {
          width: parent.width
          label: root.tr("settings.ipv6")
          checked: root.ipv6Val
          onToggled: function(val) { root.ipv6Val = val }
        }

        Toggle {
          objectName: "vpnSuperStrictToggle"
          width: parent.width
          label: root.tr("settings.superStrict")
          description: root.superStrictDescription
          enabled: !root.pending && (root.hasSuperStrictCap || root.savedSuperStrict)
          checked: root.superStrictVal
          onToggled: function(val) { root.superStrictVal = val }
        }

        Toggle {
          objectName: "vpnStrictDnsToggle"
          width: parent.width
          label: root.tr("settings.strictDns")
          enabled: !root.superStrictVal
          checked: root.strictDnsVal
          onToggled: function(val) { root.strictDnsChange = val }
        }

        Toggle {
          width: parent.width
          label: root.tr("settings.bypassRu")
          description: root.tr("settings.bypassRuDesc")
          enabled: !root.superStrictVal
          checked: root.bypassRuVal
          onToggled: function(val) { root.bypassRuVal = val }
        }

        Toggle {
          width: parent.width
          label: root.tr("settings.blockAds")
          checked: root.blockAdsVal
          onToggled: function(val) { root.blockAdsVal = val }
        }

        Toggle {
          width: parent.width
          visible: root.hasDnsLockdownCap
          label: root.tr("settings.dnsLeak")
          description: root.tr("settings.dnsLeakDesc")
          enabled: root.hasDnsLockdownCap && !root.superStrictVal
          checked: root.hasDnsLockdownCap && root.dnsLeakVal
          onToggled: function(val) {
            if (root.hasDnsLockdownCap) {
              root.dnsLeakVal = val
            }
          }
        }

        Text {
          objectName: "vpnUnsupportedSettings"
          width: parent.width
          wrapMode: Text.Wrap
          textFormat: Text.PlainText
          text: root.tr(root.hasDnsLockdownCap ? "settings.killSwitchUnsupported" : "settings.unsupported")
          color: Commons.Color.popups.text
          font.family: Commons.Style.font.family
          font.pixelSize: Commons.Style.font.bodySmall
        }

        // DNS mode is read from the profile. Current Core rejects writing it here.
        Column {
          width: parent.width
          spacing: Commons.Style.space(6)

          Text {
            textFormat: Text.PlainText
            width: parent.width
            visible: !root.superStrictVal
            text: root.tr("settings.dnsModeValue", [root.dnsModeText])
            color: Commons.Color.popups.text
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
            wrapMode: Text.WordWrap
          }

          // Read-only custom DNS note or forced StrictDns / Full tunnel explanation
          Ui.BorderSurface {
            visible: root.superStrictVal || root.isCustomMode || root.strictDnsVal || (root.service && root.service.routingMode === "full")
            width: parent.width
            height: explanationRow.implicitHeight + Commons.Style.space(12)
            radius: Commons.Style.cornerRadius
            color: Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.08)
            borderSpec: Commons.Border.controlSpec("normal", Commons.Color.accent, Commons.Color.accent)

            Row {
              id: explanationRow
              anchors.fill: parent
              anchors.margins: Commons.Style.space(6)
              spacing: Commons.Style.space(8)

              Text {
                textFormat: Text.PlainText
                text: "󰌵"
                color: Commons.Color.accent
                font.family: Commons.Style.font.family
                font.pixelSize: Commons.Style.font.bodySmall
                anchors.verticalCenter: parent.verticalCenter
              }

              Text {
                textFormat: Text.PlainText
                width: parent.width - Commons.Style.space(28)
                text: root.dnsExplanationText
                color: Commons.Color.popups.text
                wrapMode: Text.Wrap
                font.family: Commons.Style.font.family
                font.pixelSize: Commons.Style.font.caption
                anchors.verticalCenter: parent.verticalCenter
              }
            }
          }

          // Descriptive caption for the selected mode when not forced
          Text {
            textFormat: Text.PlainText
            visible: !root.superStrictVal && !root.isCustomMode && !root.strictDnsVal && !(root.service && root.service.routingMode === "full") && root.dnsExplanationText.length > 0
            width: parent.width
            wrapMode: Text.Wrap
            color: Commons.Color.popups.text
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.caption
            text: root.dnsExplanationText
          }
        }

        // Excluded CIDR subnets
        Column {
          width: parent.width
          spacing: Commons.Style.space(4)

          Text {
            textFormat: Text.PlainText
            text: root.tr("settings.excludeCidr")
            color: Commons.Color.popups.text
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
          }

          Editor {
            id: cidrEdit
            enabled: !root.superStrictVal
            objectName: "vpnSettingsCidrs"
            width: parent.width
            height: Commons.Style.space(90)
            text: root.cidrsVal
            label: root.tr("settings.excludeCidr")
            placeholderText: root.tr("settings.excludeCidrPlaceholder")
            onSubmitted: root.submit()
          }

        }
      }
    }
  }
  Ui.BorderSurface {
    id: actionBar
    objectName: "vpnSettingsActions"
    z: 2
    width: parent.width
    height: actions.implicitHeight + Commons.Style.space(16)
    y: root.viewport ? Math.max(0, root.viewport.contentY + root.viewport.height - root.viewportOffset - height)
      : column.implicitHeight + Commons.Style.space(12)
    color: Commons.Color.popups.background
    radius: Commons.Style.cornerRadius
    borderSpec: Commons.Border.controlSpec("normal", Commons.Color.popups.text, Commons.Color.accent)
    // Consume presses on the footer padding before they reach a scrolled toggle.
    MouseArea { anchors.fill: parent }
    Flow {
      id: actions
      x: Commons.Style.space(8); y: Commons.Style.space(8)
      width: parent.width - Commons.Style.space(16)
      spacing: Commons.Style.space(8)
      Button {
        objectName: "vpnSettingsSave"
        text: root.tr("settings.save")
        variant: "primary"
        enabled: root.canWrite
        busy: root.pending
        onClicked: root.submit()
      }
      Button {
        objectName: "vpnSettingsRevert"
        text: root.tr(root.changedElsewhere && root.canEdit ? "settings.discardDraft" : root.canEdit || root.pending ? "settings.revert" : "action.refresh")
        enabled: !!root.service && !root.pending && !root.reading && !root.service.settingsSaving
        onClicked: {
          if (!root.canEdit) {
            root.saveNotice = ""
            root.service.getSettings()
            return
          }
          root.resetDraft(); root.saveNotice = "settings.reverted"; root.noticeError = false
          feedback.reveal()
        }
      }
    }
  }
}
