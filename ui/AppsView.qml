pragma ComponentBehavior: Bound

import QtQuick
import "../lib/Focus.js" as Focus
import qs.Ui as Ui
import qs.Commons as Commons
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import "../lib/I18n.js" as I18n
import "../lib/Model.js" as Model

Item {
  id: root
  objectName: "vpnAppsView"
  property var service: null
  property Flickable viewport: null
  property var appLibrary: null
  property int i18nRevision: service ? service.i18nRevision : 0
  property string searchQuery: ""
  readonly property bool editableMode: !!root.service && root.routingMode === "split" && !root.service.superStrictMode
  readonly property bool pending: !root.editableMode || !root.service.appsLoaded ||
    !!root.service.foregroundPending || !!root.service.transportStalled
  readonly property bool showList: root.editableMode && (root.service.appsLoaded || root.service.confirmingApps)

  function tr(key, args) {
    var _ = root.i18nRevision
    return root.service && typeof root.service.tr === "function" ? root.service.tr(key, args) : I18n.t(key, args)
  }

  implicitWidth: parent ? parent.width : Commons.Style.space(480)
  implicitHeight: appEditor.visible ? appEditor.y + appEditor.implicitHeight : column.implicitHeight
  readonly property string routingMode: service ? service.routingMode : "split"
  readonly property string routingAppsMode: service ? service.routingAppsMode : "include"
  readonly property var configuredApps: !service || !service.apps ? [] : (routingAppsMode === "include" ? service.apps.include : service.apps.exclude) || []
  // Shared reactive host model; no helper, polling or shell IPC command.
  property var windowToplevels: Hyprland.toplevels.values
  property bool otherProcessesExpanded: false
  onSearchQueryChanged: root.otherProcessesExpanded = root.searchQuery.trim().length > 0
  readonly property var suggestions: Model.runningApplications(root.service ? root.service.apps : null, root.searchQuery, root.windowToplevels)
  readonly property var runningApps: root.suggestions.filter(function(app) { return !!app.desktopId || app.hasWindow })
  readonly property var otherProcesses: root.suggestions.filter(function(app) { return !app.desktopId && !app.hasWindow })
  readonly property bool hasSuggestions: !!(service && service.apps && Array.isArray(service.apps.runningApps))

  // Group membership uses live window metadata. A Repeater only needs the
  // displayed fields, so an unchanged group keeps its buttons and focus.
  function rowData(app) {
    return {name: app.name, displayName: app.displayName, icon: app.icon}
  }

  function appIconSource(name) {
    // Match the dock: the shell index also finds icons added after startup.
    if (root.appLibrary && typeof root.appLibrary.iconSource === "function") return root.appLibrary.iconSource(name)
    return Quickshell.iconPath(name, true) || Quickshell.iconPath("application-x-executable", true)
  }

  function included(name) {
    var folded = String(name).toUpperCase()
    return root.configuredApps.some(function(app) { return app.toUpperCase() === folded })
  }

  function addApp(name, onDone) {
    if (!name || !root.service || root.pending) return
    var trimmed = String(name).trim()
    if (!trimmed || trimmed.length > 256) return
    var list = root.configuredApps.slice()
    if (!root.included(trimmed)) {
      list.push(trimmed)
      root.service.setApps(root.routingAppsMode, list, onDone)
    } else if (onDone) onDone()
  }

  function removeApp(name) {
    if (root.service && !root.pending) root.service.setApps(root.routingAppsMode, root.configuredApps.filter(function(item) { return item !== name }))
  }

  Column {
    id: column
    width: parent.width
    spacing: Commons.Style.space(10)

    RoutingControls {
      width: parent.width
      service: root.service
      i18nRevision: root.i18nRevision
    }
    Text {
      visible: root.editableMode && !root.showList
      width: parent.width
      text: root.tr(root.service && root.service.appsLoadFailed ? "apps.unavailable" : "home.appsLoading")
      textFormat: Text.PlainText
      wrapMode: Text.Wrap
      color: Commons.Color.popups.text
      font.family: Commons.Style.font.family
      font.pixelSize: Commons.Style.font.body
    }
    Button {
      objectName: "vpnReloadApps"
      visible: root.editableMode && !root.showList && !root.service.appsRead
      enabled: visible && !root.service.transportStalled && !root.service.foregroundPending
      text: root.tr("apps.reload")
      onClicked: root.service.getApps()
    }
  }
  Column {
    id: appEditor
    objectName: "vpnAppListEditor"
    visible: root.showList
    y: column.implicitHeight + column.spacing
    width: parent.width
    spacing: column.spacing
    // When the saved list grows above the viewport, keep the picker anchored
    // to where the user is now, even if they scrolled while waiting.
    property real previousHeaderY: -1
    onPositioningComplete: {
      var delta = runningHeader.y - previousHeaderY
      var view = root.viewport
      if (previousHeaderY >= 0 && delta && visible && view && runningHeader.mapToItem(view, 0, 0).y <= delta)
        view.contentY = Math.max(0, view.contentY + delta)
      previousHeaderY = runningHeader.y
    }
    Text {
      textFormat: Text.PlainText
      width: parent.width
      text: root.tr("apps.matchHint")
      wrapMode: Text.WordWrap
      color: Commons.Color.popups.text
      font.family: Commons.Style.font.family
      font.pixelSize: Commons.Style.font.caption
    }

    RowLayout {
      width: parent.width
      TextField {
        id: customAppInput
        enabled: !root.pending
        Layout.fillWidth: true
        placeholderText: root.tr("apps.customAppPlaceholder")
        accessibleLabel: root.tr("apps.manualLabel")
        onAccepted: root.addApp(text, function() { customAppInput.clear() })
      }
      Button {
        readonly property string entry: customAppInput.text.trim()
        readonly property bool duplicate: !!entry && root.included(entry)
        text: root.tr(duplicate ? "apps.duplicate" : "apps.addApp")
        variant: "primary"
        enabled: !root.pending && !!entry && !duplicate && entry.length <= 256
        onClicked: root.addApp(customAppInput.text, function() { customAppInput.clear() })
      }
    }

    Text {
      textFormat: Text.PlainText
      width: parent.width
      visible: customAppInput.text.trim().length > 256
      text: root.tr("apps.longName")
      wrapMode: Text.Wrap
      color: Commons.Color.urgent
      font.family: Commons.Style.font.family
      font.pixelSize: Commons.Style.font.bodySmall
    }
    Text {
      textFormat: Text.PlainText
      text: root.tr(root.routingAppsMode === "exclude" ? "apps.excluded" : "apps.included", [root.configuredApps.length])
      color: Commons.Color.popups.text
      font.family: Commons.Style.font.family
      font.pixelSize: Commons.Style.font.title
    }
    Text {
      textFormat: Text.PlainText
      visible: !root.configuredApps.length
      width: parent.width
      text: root.tr("apps.empty")
      wrapMode: Text.WordWrap
      color: Commons.Color.popups.text
      font.family: Commons.Style.font.family
      font.pixelSize: Commons.Style.font.bodySmall
    }
    Repeater {
      model: root.configuredApps
      Ui.BorderSurface {
        id: configuredRow
        required property string modelData
        width: column.width
        height: Commons.Style.spacing.controlHeight + Commons.Style.space(8)
        radius: Commons.Style.cornerRadius
        color: Commons.Style.normalFill
        borderSpec: Commons.Border.controlSpec("normal", Commons.Color.popups.text, Commons.Color.accent)

        RowLayout {
          anchors.fill: parent
          anchors.margins: Commons.Style.space(4)
          Text {
            textFormat: Text.PlainText
            Layout.fillWidth: true
            Layout.leftMargin: Commons.Style.space(6)
            text: configuredRow.modelData
            id: fullName1
            elide: Text.ElideMiddle
            activeFocusOnTab: truncated
            Accessible.role: Accessible.StaticText
            Accessible.name: text
            onActiveFocusChanged: if (activeFocus) Qt.callLater(function() { Focus.reveal(fullName1) })
            HoverHandler { id: nameHover1 }
            Ui.PanelToolTip {
              width: Math.min(implicitWidth, Commons.Style.space(360))
              visible: fullName1.truncated && (nameHover1.hovered || fullName1.activeFocus)
              text: fullName1.text
              timeout: 0
              contentItem: Text {
                width: Math.min(implicitWidth, Commons.Style.space(340))
                text: fullName1.text
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: Commons.Color.tooltip.text
                font.family: Commons.Style.font.family
                font.pixelSize: Commons.Style.font.bodySmall
                padding: Commons.Style.spacing.controlPaddingX
              }
            }
            color: Commons.Color.popups.text
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
          }
          IconButton {
            enabled: !root.pending
            icon: "󰅖"
            tooltipText: root.tr("apps.removeApp", [configuredRow.modelData])
            onClicked: root.removeApp(configuredRow.modelData)
          }
        }
      }
    }

    Text {
      id: runningHeader
      textFormat: Text.PlainText
      text: root.tr("apps.runningHeader")
      color: Commons.Color.popups.text
      font.family: Commons.Style.font.family
      font.pixelSize: Commons.Style.font.title
    }
    TextField {
      width: parent.width
      visible: root.hasSuggestions
      placeholderText: root.tr("apps.searchPlaceholder")
      clearLabel: root.tr("action.clearSearch")
      onTextChanged: root.searchQuery = text
    }
    Text {
      textFormat: Text.PlainText
      visible: !root.runningApps.length && !root.otherProcesses.length
      width: parent.width
      text: root.service && root.service.activeOperation === "apps.list" && !root.service.appsLoaded ? root.tr("list.loading") : !root.hasSuggestions ? root.tr("apps.legacyHint") : root.searchQuery.trim() ? root.tr("apps.noMatches") : root.tr("apps.runningEmpty")
      wrapMode: Text.WordWrap
      color: Commons.Color.popups.text
      font.family: Commons.Style.font.family
      font.pixelSize: Commons.Style.font.bodySmall
    }
    Component {
      id: applicationRow
      Ui.BorderSurface {
        id: appDelegate
        required property var modelData
        objectName: "vpnAppRow-" + appDelegate.modelData.name
        width: column.width
        height: appRow.implicitHeight + Commons.Style.space(12)
        radius: Commons.Style.cornerRadius
        color: Commons.Style.normalFill
        borderSpec: Commons.Border.controlSpec("normal", Commons.Color.popups.text, Commons.Color.accent)

        RowLayout {
          id: appRow
          anchors.fill: parent
          anchors.margins: Commons.Style.space(6)
          spacing: Commons.Style.space(10)
          Image {
            Layout.preferredWidth: Commons.Style.space(28)
            Layout.preferredHeight: Commons.Style.space(28)
            objectName: "vpnAppIcon-" + appDelegate.modelData.name
            source: root.appIconSource(appDelegate.modelData.icon)
            sourceSize: Qt.size(Commons.Style.space(28), Commons.Style.space(28))
            fillMode: Image.PreserveAspectFit
          }
          Column {
            Layout.fillWidth: true
            spacing: Commons.Style.space(2)
            Text {
              textFormat: Text.PlainText
              width: parent.width
              text: appDelegate.modelData.displayName
              id: fullName2
              elide: Text.ElideMiddle
              activeFocusOnTab: truncated
              Accessible.role: Accessible.StaticText
              Accessible.name: text
              onActiveFocusChanged: if (activeFocus) Qt.callLater(function() { Focus.reveal(fullName2) })
              HoverHandler { id: nameHover2 }
              Ui.PanelToolTip {
                width: Math.min(implicitWidth, Commons.Style.space(360))
                visible: fullName2.truncated && (nameHover2.hovered || fullName2.activeFocus)
                text: fullName2.text
                timeout: 0
                contentItem: Text {
                  width: Math.min(implicitWidth, Commons.Style.space(340))
                  text: fullName2.text
                  textFormat: Text.PlainText
                  wrapMode: Text.Wrap
                  color: Commons.Color.tooltip.text
                  font.family: Commons.Style.font.family
                  font.pixelSize: Commons.Style.font.bodySmall
                  padding: Commons.Style.spacing.controlPaddingX
                }
              }
              color: Commons.Color.popups.text
              font.family: Commons.Style.font.family
              font.pixelSize: Commons.Style.font.bodySmall
            }
            Text {
              textFormat: Text.PlainText
              width: parent.width
              text: root.tr("apps.matchName", [appDelegate.modelData.name])
              id: fullName3
              elide: Text.ElideMiddle
              activeFocusOnTab: truncated
              Accessible.role: Accessible.StaticText
              Accessible.name: text
              onActiveFocusChanged: if (activeFocus) Qt.callLater(function() { Focus.reveal(fullName3) })
              HoverHandler { id: nameHover3 }
              Ui.PanelToolTip {
                width: Math.min(implicitWidth, Commons.Style.space(360))
                visible: fullName3.truncated && (nameHover3.hovered || fullName3.activeFocus)
                text: fullName3.text
                timeout: 0
                contentItem: Text {
                  width: Math.min(implicitWidth, Commons.Style.space(340))
                  text: fullName3.text
                  textFormat: Text.PlainText
                  wrapMode: Text.Wrap
                  color: Commons.Color.tooltip.text
                  font.family: Commons.Style.font.family
                  font.pixelSize: Commons.Style.font.bodySmall
                  padding: Commons.Style.spacing.controlPaddingX
                }
              }
              color: Commons.Color.popups.text
              font.family: Commons.Style.font.family
              font.pixelSize: Commons.Style.font.caption
            }
          }
          Text {
            visible: appButton.selected
            text: root.tr("apps.selected")
            textFormat: Text.PlainText
            color: Commons.Color.popups.text
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
          }
          Button {
            id: appButton
            readonly property bool selected: root.included(appDelegate.modelData.name)
            visible: !selected
            accessibleLabel: root.tr("apps.addNamed", [appDelegate.modelData.name])
            text: root.tr("action.add")
            enabled: !root.pending && !appButton.selected
            onClicked: root.addApp(appDelegate.modelData.name)
          }
        }
      }
    }
    Repeater {
      model: root.runningApps.map(root.rowData)
      delegate: applicationRow
    }
    Button {
      objectName: "vpnOtherProcessesToggle"
      width: parent.width
      visible: root.otherProcesses.length > 0
      icon: root.otherProcessesExpanded ? "󰅀" : "󰅂"
      text: root.tr("apps.otherProcesses", [root.otherProcesses.length])
      onClicked: root.otherProcessesExpanded = !root.otherProcessesExpanded
    }
    Repeater {
      model: root.otherProcessesExpanded ? root.otherProcesses.map(root.rowData) : []
      delegate: applicationRow
    }

  }
}
