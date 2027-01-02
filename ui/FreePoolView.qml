import QtQuick
import qs.Ui as Ui
import qs.Commons as Commons
import "../lib/Model.js" as Model
import "../lib/I18n.js" as I18n

Item {
  id: root
  objectName: "vpnFreePoolView"

  property var service: null
  property var review: null
  readonly property var labels: {
    var _ = root.i18nRevision
    return Model.entryLabels(root.service ? root.service.freeServers : [], "free.fallbackName", ({t: root.tr}))
  }
  readonly property bool loading: !!service && ["free.list", "free.refresh"].indexOf(service.activeOperation) !== -1
  readonly property bool loadFailed: !!service && !!service.lastError && ["free.list", "free.refresh"].indexOf(service.lastErrorMethod) !== -1
  property bool showLatency: true
  property int i18nRevision: service ? service.i18nRevision : 0

  function tr(key, args) {
    var _ = i18nRevision
    return root.service && typeof root.service.tr === "function" ? root.service.tr(key, args) : I18n.t(key, args)
  }

  implicitWidth: parent ? parent.width : Commons.Style.space(480)
  implicitHeight: column.implicitHeight

  Column {
    id: column
    width: parent.width
    spacing: Commons.Style.space(10)

    // Header action row
    Row {
      width: parent.width
      spacing: Commons.Style.space(8)

      Button {
        icon: "󰓦"
        busy: root.loading
        text: root.tr("free.refresh")
        variant: "primary"
        onClicked: if (root.service) root.service.refreshFree()
      }
    }

    Text {
      objectName: "vpnFreePoolTestResult"
      width: parent.width
      visible: text.length > 0
      text: {
        var _ = root.i18nRevision
        return root.service ? Model.testText(root.service.freeTest, root.service.freeServers, ({ t: root.tr })) : ""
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
        return root.service ? Model.verificationText(root.service.freeVerification, root.service.freeServers, ({ t: root.tr })) : ""
      }
      textFormat: Text.PlainText
      wrapMode: Text.WordWrap
      color: Commons.Color.popups.text
      font.family: Commons.Style.font.family
      font.pixelSize: Commons.Style.font.bodySmall
    }

    // Empty state
    Ui.BorderSurface {
      visible: !root.service || !root.service.freeServers || root.service.freeServers.length === 0
      width: parent.width
      height: Math.max(Commons.Style.space(120), emptyContent.implicitHeight + Commons.Style.space(32))
      radius: Commons.Style.cornerRadius
      color: Commons.Style.normalFill
      borderSpec: Commons.Border.controlSpec("normal", Commons.Color.popups.text, Commons.Color.accent)

      Column {
        id: emptyContent
        width: parent.width - Commons.Style.space(32)
        anchors.centerIn: parent
        spacing: Commons.Style.space(8)

        Text {
          textFormat: Text.PlainText
          anchors.horizontalCenter: parent.horizontalCenter
          text: "󰇧"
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
          text: root.loading ? root.tr("free.loading") : !root.service || root.loadFailed ? root.tr("state.unavailable") : root.tr("free.empty")
          color: Commons.Color.popups.text
          font.family: Commons.Style.font.family
          font.pixelSize: Commons.Style.font.bodySmall
        }
      }
    }

    // Free servers list
    Repeater {
      model: root.service ? root.service.freeServers : []

      Ui.BorderSurface {
        id: freeRow
        readonly property string probeOperation: Model.probeOperation(root.service, "free", modelData.id)
        objectName: "vpnFreeRow-" + modelData.id
        width: column.width
        height: rowItem.implicitHeight + Commons.Style.space(20)
        radius: Commons.Style.cornerRadius
        color: Commons.Style.normalFill
        borderSpec: Commons.Border.controlSpec("normal", Commons.Color.popups.text, Commons.Color.accent)

        Column {
          id: rowItem
          x: Commons.Style.space(10); y: x
          width: parent.width - x * 2
          spacing: Commons.Style.space(8)
          EntryName {
            id: title
            width: parent.width
            text: root.labels[modelData.id] || ""
          }

          Column {
            width: parent.width
            spacing: Commons.Style.space(6)
            Row {
              height: latencyPill.height
              spacing: Commons.Style.space(6)

              Rectangle {
                height: Commons.Style.space(16)
                width: protoBadge.implicitWidth + Commons.Style.space(8)
                radius: Commons.Style.cornerRadius
                color: Commons.Style.hoverFill

                Text {
                  textFormat: Text.PlainText
                  id: protoBadge
                  anchors.centerIn: parent
                  text: Model.protocolDisplay(modelData.protocol, ({ t: root.tr }))
                  color: Commons.Color.popups.text
                  font.family: Commons.Style.font.family
                  font.pixelSize: Commons.Style.font.caption
                }
              }

              LatencyPill {
                id: latencyPill
                visible: root.showLatency && known && (["ok", "slow", "verified"].indexOf(modelData.status) !== -1
                    || !!(root.service && root.service.freeTest && root.service.freeTest.id === modelData.id
                      && root.service.freeTest.reachable === true && root.service.freeTest.latencyMs === modelData.latencyMs))
                latency: modelData.latencyMs
                label: Model.formatLatency(modelData.latencyMs, ({ t: root.tr }))
                anchors.verticalCenter: parent.verticalCenter
              }
            }
            Text {
              objectName: "vpnProbeOperation-" + modelData.id
              width: parent.width
              visible: freeRow.probeOperation !== ""
              text: root.tr(freeRow.probeOperation === "verify" ? "verify.pending" : "test.pending")
              textFormat: Text.PlainText
              wrapMode: Text.Wrap
              color: Commons.Color.popups.text
              font.family: Commons.Style.font.family
              font.pixelSize: Commons.Style.font.caption
            }
          }

          Text {
            objectName: "vpnFreeAdmission-" + modelData.id
            width: parent.width
            text: root.tr(modelData.status === "verified" ? "free.verified" : "free.verifyFirst")
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            color: Commons.Color.popups.text
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
          }
          Flow {
            id: freeActions
            width: parent.width
            spacing: Commons.Style.space(8)

            IconButton {
              icon: "󰓅"
              busy: freeRow.probeOperation === "test"
              tooltipText: root.tr("action.test")
              accessibleLabel: root.tr("action.testNamed", [title.text])
              enabled: !!root.service && !root.service.foregroundPending && !root.service.transportStalled
              onClicked: if (root.service) root.service.testFree(modelData.id)
            }

            Button {
              text: root.tr("free.check")
              busy: freeRow.probeOperation === "verify"
              tooltipText: root.tr("action.verify")
              accessibleLabel: root.tr("action.verifyNamed", [title.text])
              enabled: !!root.service && !root.service.foregroundPending && !root.service.transportStalled
              onClicked: if (root.service) root.service.verifyFree(modelData.id)
            }

            Button {
              id: apply
              visible: modelData.status === "verified"
              text: root.tr("free.apply")
              variant: "normal"
              enabled: modelData.status === "verified" && !!root.service && !root.service.foregroundPending && !root.service.transportStalled
              onClicked: if (root.review) root.review.ask("free", modelData, title.text, apply)
            }
          }
        }
      }
    }
    Button {
      objectName: "vpnLoadMoreFreePool"
      text: root.tr("list.loadMore")
      visible: !!root.service && root.service.freeServers.length < root.service.freeTotal
      enabled: !!root.service && !root.service.foregroundPending && !root.service.transportStalled
      onClicked: root.service.listFree(root.service.freeServers.length, 100)
    }
  }
}
