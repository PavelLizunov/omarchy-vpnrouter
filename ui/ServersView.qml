import QtQuick
import QtQuick.Controls as Controls
import "../lib/Focus.js" as Focus
import qs.Ui as Ui
import qs.Commons as Commons
import "../lib/Model.js" as Model
import "../lib/I18n.js" as I18n

Item {
  id: root
  objectName: "vpnServersView"

  property real availableHeight: 0
  property var service: null
  property var review: null
  readonly property var labels: {
    var _ = root.i18nRevision
    return Model.entryLabels(root.service ? root.service.servers : [], "servers.unnamed", ({t: root.tr}))
  }
  property bool showLatency: true
  property int i18nRevision: service ? service.i18nRevision : 0
  property string searchQuery: ""
  signal addSubscriptionRequested()
  property bool showImportBox: false
  property bool pending: false
  property string noticeKey: ""
  property int invalidLine: 0
  property bool noticeError: false
  readonly property bool autoSelectAvailable: !!service && !!service.capabilities && service.capabilities.serverAutoSelect === true && !service.superStrictMode
  readonly property bool autoSelecting: !!service && !!service.selectingServer

  function tr(key, args) {
    var _ = i18nRevision
    return root.service && typeof root.service.tr === "function" ? root.service.tr(key, args) : I18n.t(key, args)
  }

  function restoreEntryFocus() {
    Qt.callLater(function() { if (root.visible) importToggleBtn.forceActiveFocus() })
  }

  function selectManual(id) {
    if (!root.service || root.autoSelecting) return
    root.noticeKey = ""
    root.service.selectServer(id)
  }

  function cancelForm() {
    if (root.pending) return
    importArea.text = ""
    root.noticeKey = ""
    root.showImportBox = false
    root.restoreEntryFocus()
  }

  function openImportForm() {
    if (root.pending) return
    root.noticeKey = ""
    root.showImportBox = true
    Qt.callLater(function() { importArea.forceActiveFocus() })
  }

  function submit() {
    if (!root.service || root.pending) return
    feedback.reveal()
    if (!importArea.text.trim()) { root.noticeError = true; root.noticeKey = "form.required"; return }
    root.invalidLine = Model.missingLinkLine(importArea.text)
    if (root.invalidLine) { root.noticeError = true; root.noticeKey = "servers.invalidLine"; return }
    var multiple = importArea.text.trim().split(/\r\n?|\n/).filter(function(line) { return line.trim().indexOf("://") > 0 }).length > 1
    root.pending = true; root.noticeError = false; root.noticeKey = "operation.pending"
    root.service.importServers(importArea.text.trim(), function() {
      root.pending = false; root.noticeKey = multiple ? "servers.multiImported" : "servers.imported"
      importArea.text = ""; root.showImportBox = false
      root.restoreEntryFocus()
    }, function(err) {
      root.pending = false; root.noticeError = true
      root.noticeKey = err && err.code === "invalid_argument" ? "servers.invalidImport" : err && err.code === "format_error" ? "form.tooLarge" : "form.failed"
    })
  }

  implicitWidth: parent ? parent.width : Commons.Style.space(480)
  implicitHeight: availableHeight > 0 ? availableHeight : column.implicitHeight

  readonly property var filteredServers: Model.groupedServers(service ? service.servers : [], searchQuery)

  Column {
    id: column
    width: parent.width
    spacing: Commons.Style.space(10)

    // Top action bar
    Flow {
      id: actionBar
      visible: !root.showImportBox
      width: parent.width
      spacing: Commons.Style.space(8)

      TextField {
        id: searchField
        width: {
          var remaining = actionBar.width - actions.implicitWidth - actionBar.spacing
          return remaining >= Commons.Style.space(100) ? remaining : actionBar.width
        }
        placeholderText: root.tr("servers.searchPlaceholder")
        clearLabel: root.tr("action.clearSearch")
        onTextChanged: root.searchQuery = text
      }

      Row {
        id: actions
        spacing: actionBar.spacing

        Button {
          objectName: "vpnServerAutoSelect"
          visible: root.autoSelectAvailable
          enabled: visible && root.service.serversLoaded && root.service.servers.length > 0 &&
            !root.service.foregroundPending && !root.service.busy && !root.service.controlPending && !root.service.transportStalled && !root.service.unconfirmedTunnel
          busy: root.autoSelecting
          text: root.tr(root.autoSelecting ? "servers.autoSelecting" : "servers.autoSelect")
          onClicked: {
            root.noticeKey = ""
            root.service.autoSelectServer(function(res) {
              if (!searchField || !root) return
              searchField.text = ""
              root.noticeError = false
              root.noticeKey = res.state === "connected" ? "servers.verifiedActive" : "servers.verifiedSelected"
            })
          }
        }

        IconButton {
          objectName: "vpnCancelServerAutoSelect"
          visible: root.autoSelecting
          icon: "󰅖"
          tooltipText: root.tr("action.cancel")
          onClicked: root.service.cancel(root.service.queuedConnection ? root.service.queuedConnection.id : root.service.activeRequestId)
        }

        Button {
          id: importToggleBtn
          text: "+ " + root.tr("action.import")
          variant: "normal"
          enabled: !root.pending && !root.autoSelecting
          onClicked: root.openImportForm()
        }
      }
    }

    Notice {
      objectName: "vpnServersError"
      detailsHeightLimit: root.availableHeight > 0
        ? Math.min(Commons.Style.space(160), Math.max(Commons.Style.space(48), root.availableHeight / 4))
        : Commons.Style.space(160)
      width: parent.width
      text: root.service ? root.service.lastErrorText : ""
      error: true
      dismissLabel: root.tr("action.dismiss")
      dismissible: !root.pending
      onDismissed: if (root.service) root.service.clearLastError()
    }

    Notice {
      id: feedback
      width: parent.width
      text: root.noticeKey ? root.tr(root.noticeKey, [root.invalidLine]) : ""
      errorField: root.showImportBox ? importArea : null
      error: root.noticeError
      dismissLabel: root.tr("action.dismiss")
      dismissible: !root.pending
      onDismissed: root.noticeKey = ""
    }


    Text {
      objectName: "vpnServersTestResult"
      width: parent.width
      visible: text.length > 0
      text: {
        var _ = root.i18nRevision
        return root.service ? Model.testText(root.service.serverTest, root.service.servers, ({ t: root.tr })) : ""
      }
      textFormat: Text.PlainText
      wrapMode: Text.WordWrap
      color: Commons.Color.popups.text
      font.family: Commons.Style.font.family
      font.pixelSize: Commons.Style.font.bodySmall
    }

    Text {
      width: parent.width
      visible: text.length > 0
      text: {
        var _ = root.i18nRevision
        return root.service ? Model.verificationText(root.service.serverVerification, root.service.servers, ({ t: root.tr })) : ""
      }
      textFormat: Text.PlainText
      wrapMode: Text.WordWrap
      color: Commons.Color.popups.text
      font.family: Commons.Style.font.family
      font.pixelSize: Commons.Style.font.bodySmall
    }

    // Keep search and operation feedback outside the scrolling server content.
    Flickable {
      objectName: "vpnServerListViewport"
      width: parent.width
      height: root.availableHeight > 0 ? Math.max(0, root.availableHeight - y) : serverRows.implicitHeight
      clip: true
      contentWidth: width
      contentHeight: serverRows.implicitHeight
      boundsBehavior: Flickable.StopAtBounds
      Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }
      Column {
        id: serverRows
        width: parent.width
        spacing: Commons.Style.space(10)

        // Collapsible Import Form
        Ui.BorderSurface {
          visible: root.showImportBox
          width: parent.width
          height: importCol.implicitHeight + Commons.Style.space(20)
          radius: Commons.Style.cornerRadius
          color: Commons.Style.hoverFill
          borderSpec: Commons.Border.controlSpec("normal", Commons.Color.popups.text, Commons.Color.accent)

          Column {
            id: importCol
            anchors.fill: parent
            anchors.margins: Commons.Style.space(10)
            spacing: Commons.Style.space(8)

            Text {
              textFormat: Text.PlainText
              text: root.tr("servers.importTitle")
              color: Commons.Color.popups.text
              font.family: Commons.Style.font.family
              font.pixelSize: Commons.Style.font.title
            }

            Text {
              text: root.tr("servers.importHelp")
              width: parent.width
              textFormat: Text.PlainText
              wrapMode: Text.Wrap
              color: Commons.Color.popups.text
              font.family: Commons.Style.font.family
              font.pixelSize: Commons.Style.font.bodySmall
            }

            Editor {
              id: importArea
              onTextChanged: if (!root.pending && root.noticeError) { root.noticeKey = ""; root.invalidLine = 0 }
              objectName: "vpnServerImport"
              width: parent.width
              height: Commons.Style.space(90)
              enabled: !root.pending
              label: root.tr("servers.importTitle")
              placeholderText: root.tr("servers.importPlaceholder")
              onSubmitted: root.submit()
            }

            Row {
              spacing: Commons.Style.space(8)

              Button {
                text: root.tr("servers.importBtn")
                variant: "primary"
                busy: root.pending
                enabled: !root.pending
                onClicked: root.submit()
              }

              Button {
                text: root.tr("action.cancel")
                variant: "subtle"
                enabled: !root.pending
                onClicked: root.cancelForm()
              }
            }
          }
        }
        // Empty state
        Ui.BorderSurface {
          visible: !root.showImportBox && root.filteredServers.length === 0
          width: parent.width
          height: emptyColumn.implicitHeight + Commons.Style.space(32)
          radius: Commons.Style.cornerRadius
          color: Commons.Style.normalFill
          borderSpec: Commons.Border.controlSpec("normal", Commons.Color.popups.text, Commons.Color.accent)

          Column {
            id: emptyColumn
            width: parent.width - Commons.Style.space(24)
            anchors.centerIn: parent
            spacing: Commons.Style.space(8)

            Text {
              textFormat: Text.PlainText
              anchors.horizontalCenter: parent.horizontalCenter
              text: "󰒋"
              color: Commons.Color.popups.text
              font.family: Commons.Style.font.family
              font.pixelSize: Commons.Style.font.display
            }

            Text {
              textFormat: Text.PlainText
              anchors.horizontalCenter: parent.horizontalCenter
              width: parent.width
              horizontalAlignment: Text.AlignHCenter
              wrapMode: Text.WordWrap
              text: root.service && root.service.activeOperation === "servers.list" && !root.service.serversLoaded ? root.tr("list.loading") : root.searchQuery.trim() ? root.tr("servers.noMatches") : root.tr("servers.empty")
              color: Commons.Color.popups.text
              font.family: Commons.Style.font.family
              font.pixelSize: Commons.Style.font.bodySmall
            }
            Button {
              anchors.horizontalCenter: parent.horizontalCenter
              visible: root.service && root.service.serversLoaded && root.service.servers.length === 0
              text: root.tr("firstRun.addSubscription")
              variant: "primary"
              onClicked: root.addSubscriptionRequested()
            }
          }
        }


        Repeater {
          model: root.showImportBox ? [] : root.filteredServers

          Column {
            width: column.width
            spacing: Commons.Style.space(6)
            Text {
              textFormat: Text.PlainText
              visible: index === 0 || Model.serverSourceKey(root.filteredServers[index - 1]) !== Model.serverSourceKey(modelData)
              width: parent.width
              text: Model.serverSourceLabel(modelData, root.service ? root.service.subscriptions : [], ({ t: root.tr }))
              wrapMode: Text.WordWrap
              color: Commons.Color.popups.text
              font.family: Commons.Style.font.family
              font.pixelSize: Commons.Style.font.caption
              font.weight: Font.DemiBold
            }
            Ui.CursorSurface {
              id: serverRowRect
              readonly property string probeOperation: Model.probeOperation(root.service, "servers", modelData.id)
              objectName: "vpnServerRow-" + modelData.id
              activeFocusOnTab: true
              enabled: !root.autoSelecting
              onActiveFocusChanged: if (activeFocus) Qt.callLater(function() { Focus.reveal(serverRowRect) })
              Keys.onReturnPressed: root.selectManual(modelData.id)
              Keys.onEnterPressed: root.selectManual(modelData.id)
              Keys.onSpacePressed: root.selectManual(modelData.id)
              Accessible.role: Accessible.RadioButton
              Accessible.name: root.labels[modelData.id] || ""
              Accessible.onPressAction: if (enabled) root.selectManual(modelData.id)
              Accessible.checked: modelData.selected === true
              width: column.width
              height: rowContent.implicitHeight + Commons.Style.space(16)
              radius: Commons.Style.cornerRadius
              current: modelData.selected === true
              hasCursor: rowMouse.containsMouse || activeFocus
              foreground: Commons.Color.popups.text
              borderSpec: activeFocus ? Commons.Border.controlSpec("focus", foreground, accent)
                : hasCursor ? Commons.Border.controlSpec("hover-cursor", foreground, accent)
                : Commons.Border.controlSpec(current ? "selected" : "normal", foreground, accent)

              // Row selection MouseArea in its own background/selection domain (z: 0)
              // Bounded to cover the row up to rowActions so it never overlaps the action buttons
              MouseArea {
                id: rowMouse
                z: 0
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                anchors.rightMargin: rowActions.width + Commons.Style.space(16)
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  root.selectManual(modelData.id)
                }
              }

              Row {
                id: rowContent
                z: 1
                anchors.fill: parent
                anchors.margins: Commons.Style.space(8)
                spacing: Commons.Style.space(10)

                // Selection Radio / Check indicator
                Rectangle {
                  width: Commons.Style.space(18)
                  height: width
                  radius: width / 2
                  anchors.verticalCenter: parent.verticalCenter
                  color: "transparent"
                  border.color: Commons.Color.popups.text
                  border.width: 2

                  Rectangle {
                    visible: modelData.selected === true
                    width: Commons.Style.space(8)
                    height: width
                    radius: width / 2
                    anchors.centerIn: parent
                    color: Commons.Color.accent
                  }
                }

                // Name & Protocol
                Column {
                  anchors.verticalCenter: parent.verticalCenter
                  width: parent.width - rowActions.width - Commons.Style.space(38)
                  spacing: Commons.Style.space(2)

                  EntryName {
                    width: parent.width
                    text: root.labels[modelData.id] || ""
                  }
                  Flow {
                    width: parent.width
                    height: Math.max(implicitHeight, latencyPill.height)
                    spacing: Commons.Style.space(6)
                    Text {
                      visible: modelData.selected === true
                      text: root.tr("servers.selected")
                      textFormat: Text.PlainText
                      height: latencyPill.height
                      verticalAlignment: Text.AlignVCenter
                      color: Commons.Color.popups.text
                      font.family: Commons.Style.font.family
                      font.pixelSize: Commons.Style.font.caption
                    }
                    Rectangle {
                      height: latencyPill.height
                      width: protoLabel.implicitWidth + Commons.Style.space(8)
                      radius: height / 2
                      color: Commons.Style.normalFill

                      Text {
                        textFormat: Text.PlainText
                        id: protoLabel
                        anchors.centerIn: parent
                        text: Model.protocolDisplay(modelData.protocol, ({ t: root.tr }))
                        color: Commons.Color.popups.text
                        font.family: Commons.Style.font.family
                        font.pixelSize: Commons.Style.font.caption
                      }
                    }

                    LatencyPill {
                      id: latencyPill
                      visible: root.showLatency && known
                      latency: modelData.latencyMs
                      label: Model.formatLatency(modelData.latencyMs, ({ t: root.tr }))
                    }
                  }
                  Text {
                    objectName: "vpnProbeOperation-" + modelData.id
                    width: parent.width
                    visible: serverRowRect.probeOperation !== ""
                    text: root.tr(serverRowRect.probeOperation === "verify" ? "verify.pending" : "test.pending")
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    color: Commons.Color.popups.text
                    font.family: Commons.Style.font.family
                    font.pixelSize: Commons.Style.font.caption
                  }
                }

                // Action buttons domain (z: 2)
                Row {
                  id: rowActions
                  z: 2
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: Commons.Style.space(4)

                  IconButton {
                    icon: "󰓅"
                    busy: serverRowRect.probeOperation === "test"
                    tooltipText: root.tr("action.test")
                    accessibleLabel: root.tr("action.testNamed", [root.labels[modelData.id]])
                    enabled: !!root.service && !root.service.foregroundPending
                    onClicked: if (root.service) root.service.testServer(modelData.id)
                  }

                  IconButton {
                    icon: "󰄬"
                    busy: serverRowRect.probeOperation === "verify"
                    tooltipText: root.tr("action.verify")
                    accessibleLabel: root.tr("action.verifyNamed", [root.labels[modelData.id]])
                    enabled: !!root.service && !root.service.foregroundPending
                    onClicked: if (root.service) root.service.verifyServer(modelData.id)
                  }

                  IconButton {
                    id: removeServer
                    icon: "󰆴"
                    variant: "danger"
                    surfaceColor: serverRowRect.color
                    visible: modelData.removable === true
                    tooltipText: root.tr("action.remove")
                    accessibleLabel: root.tr("action.removeNamed", [root.labels[modelData.id]])
                    enabled: !!root.review && !root.service.busy && !root.service.transportStalled
                    onClicked: root.review.ask("server", modelData, root.labels[modelData.id], removeServer)
                  }
                }
              }
            }
          }
        }
        Button {
          objectName: "vpnLoadMoreServers"
          text: root.tr("list.loadMore")
          visible: !root.showImportBox && !!root.service && root.service.servers.length < root.service.serversTotal
          enabled: !!root.service && !root.service.foregroundPending
          onClicked: root.service.listServers(root.service.servers.length, 100)
        }
      }
    }
  }
}
