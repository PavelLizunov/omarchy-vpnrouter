import QtQuick
import "../lib/Model.js" as Model
import qs.Ui as Ui
import qs.Commons as Commons
import "../lib/I18n.js" as I18n

Item {
  id: root
  objectName: "vpnSubscriptionsView"

  property var service: null
  property var review: null
  readonly property var labels: {
    var _ = root.i18nRevision
    return Model.entryLabels(root.service ? root.service.subscriptions : [], "subscriptions.fallbackName", ({t: root.tr}))
  }
  readonly property bool loading: !!service && ["subscriptions.list", "subscriptions.refresh"].indexOf(service.activeOperation) !== -1
  readonly property bool loadFailed: !!service && !!service.lastError && ["subscriptions.list", "subscriptions.refresh"].indexOf(service.lastErrorMethod) !== -1
  property int i18nRevision: service ? service.i18nRevision : 0
  property bool showAddForm: false
  property string successNotice: ""
  property string errorKey: ""
  property bool pending: false
  property string refreshing: ""
  property string completed: ""
  property bool refreshError: false

  function refresh(id) {
    if (!root.service || root.refreshing || root.service.busy || root.service.transportStalled) return
    root.errorKey = ""
    root.refreshing = id || "*"
    root.completed = ""
    root.successNotice = ""
    root.service.refreshSubscription(id, function() {
      root.refreshing = ""
      root.refreshError = false
      if (id) root.completed = id
      else root.successNotice = "subscriptions.refreshAllDone"
    }, function() {
      root.refreshing = ""
      root.refreshError = true
      root.completed = id || ""
      if (!id) {
        root.errorKey = "subscriptions.refreshFailed"
        feedback.reveal()
      }
    })
  }

  function tr(key, args) {
    var _ = i18nRevision
    return root.service && typeof root.service.tr === "function" ? root.service.tr(key, args) : I18n.t(key, args)
  }

  function openForm() {
    if (root.pending) return
    root.errorKey = ""; root.successNotice = ""
    root.completed = ""
    root.showAddForm = true
    Qt.callLater(function() { subUrlInput.focusInput() })
  }

  function restoreEntryFocus() {
    Qt.callLater(function() { if (root.visible) addToggle.forceActiveFocus() })
  }

  function cancelForm() {
    if (root.pending) return
    subUrlInput.clear(); subNameInput.clear()
    root.errorKey = ""
    root.showAddForm = false
    root.restoreEntryFocus()
  }

  function submit() {
    if (!root.service || root.pending) return
    feedback.reveal()
    root.successNotice = ""
    var url = subUrlInput.text.trim()
    if (!url) { root.errorKey = "subscriptions.missingUrl"; return }
    if (url.length > 2048) { root.errorKey = "subscriptions.urlLong"; return }
    if (/\s/.test(url)) { root.errorKey = "subscriptions.urlSpace"; return }
    var schemeEnd = url.indexOf("://")
    if (schemeEnd < 0 || !/^https?$/i.test(url.slice(0, schemeEnd))) {
      root.errorKey = "subscriptions.urlScheme"; return
    }
    // An empty name falls back to the URL's host.
    var rest = url.slice(schemeEnd + 3)
    var host = rest.split(/[/?#]/)[0].replace(/^.*@/, "")
    host = host.charAt(0) === "[" ? host.slice(1, host.indexOf("]")) : host.split(":")[0]
    var name = subNameInput.text.trim() || host
    if (!host) { root.errorKey = "subscriptions.invalidUrl"; return }
    if (name.length > 256) { root.errorKey = "form.nameTooLong"; return }
    root.errorKey = ""
    root.pending = true
    subUrlInput.showPassword = false
    root.service.addSubscription(name, url, function() {
      root.pending = false
      subUrlInput.clear(); subNameInput.clear()
      root.showAddForm = false
      root.successNotice = "subscriptions.added"
      root.restoreEntryFocus()
    }, function() { root.pending = false; root.errorKey = "subscriptions.addFailed" })
  }

  implicitWidth: parent ? parent.width : Commons.Style.space(480)
  implicitHeight: column.implicitHeight

  Column {
    id: column
    width: parent.width
    spacing: Commons.Style.space(10)

    // Top action bar
    Flow {
      visible: !root.showAddForm
      width: parent.width
      spacing: Commons.Style.space(8)

      Button {
        id: addToggle
        enabled: !root.pending && !root.refreshing
        text: "+ " + root.tr("subscriptions.addTitle")
        variant: "primary"
        onClicked: root.openForm()
      }

      Button {
        icon: "󰓦"
        busy: root.refreshing === "*"
        visible: !!root.service && (root.service.subscriptions.length > 1 || root.service.subscriptionsTotal > 1)
        enabled: !root.loading && !root.service.busy && !root.service.transportStalled
        text: root.tr("subscriptions.refreshAll")
        variant: "normal"
        onClicked: root.refresh("")
      }
    }

    Notice {
      id: feedback
      width: parent.width
      text: root.showAddForm ? "" : root.errorKey ? root.tr(root.errorKey) : root.successNotice ? root.tr(root.successNotice) : ""
      error: root.errorKey !== ""
      dismissLabel: root.tr("action.dismiss")
      dismissible: !root.pending
      onDismissed: { root.errorKey = ""; root.successNotice = "" }
    }

    // Add Subscription Form
    Ui.BorderSurface {
      visible: root.showAddForm
      width: parent.width
      height: addFormCol.implicitHeight + Commons.Style.space(20)
      radius: Commons.Style.cornerRadius
      color: Commons.Style.hoverFill
      borderSpec: Commons.Border.controlSpec("normal", Commons.Color.popups.text, Commons.Color.accent)

      Column {
        id: addFormCol
        anchors.fill: parent
        anchors.margins: Commons.Style.space(10)
        spacing: Commons.Style.space(8)

        Text {
          textFormat: Text.PlainText
          text: root.tr("subscriptions.addTitle")
          color: Commons.Color.popups.text
          font.family: Commons.Style.font.family
          font.pixelSize: Commons.Style.font.title
        }

        // Secret URL field (password masked)
        Text {
          textFormat: Text.PlainText
          width: parent.width
          text: root.tr("subscriptions.urlLabel")
          wrapMode: Text.WordWrap
          color: Commons.Color.popups.text
          font.family: Commons.Style.font.family
          font.pixelSize: Commons.Style.font.caption
        }

        TextField {
          id: subUrlInput
          enabled: !root.pending
          width: parent.width
          isPassword: true
          accessibleLabel: root.tr("subscriptions.urlLabel")
          onTextChanged: if (!root.pending && root.errorKey !== "form.nameTooLong") root.errorKey = ""
          onVisibleChanged: if (!visible) showPassword = false
          passwordToggleLabel: root.tr("subscriptions.showUrl")
          passwordHideLabel: root.tr("subscriptions.hideUrl")
          placeholderText: root.tr("subscriptions.urlPlaceholder")
          onAccepted: subNameInput.focusInput()
        }

        Notice {
          width: parent.width
          text: root.errorKey && root.errorKey !== "form.nameTooLong" ? root.tr(root.errorKey) : ""
          error: true
          errorField: subUrlInput
          dismissLabel: root.tr("action.dismiss")
          dismissible: !root.pending
          onDismissed: root.errorKey = ""
        }

        Text {
          textFormat: Text.PlainText
          width: parent.width
          text: root.tr("subscriptions.nameLabel")
          wrapMode: Text.WordWrap
          color: Commons.Color.popups.text
          font.family: Commons.Style.font.family
          font.pixelSize: Commons.Style.font.caption
        }

        TextField {
          id: subNameInput
          enabled: !root.pending
          width: parent.width
          placeholderText: root.tr("subscriptions.namePlaceholder")
          accessibleLabel: root.tr("subscriptions.nameLabel")
          onTextChanged: if (root.errorKey === "form.nameTooLong") root.errorKey = ""
          onAccepted: root.submit()
        }

        Notice {
          width: parent.width
          text: root.errorKey === "form.nameTooLong" ? root.tr(root.errorKey) : root.pending ? root.tr("operation.pending") : ""
          error: root.errorKey === "form.nameTooLong"
          errorField: subNameInput
          dismissLabel: root.tr("action.dismiss")
          dismissible: !root.pending
          onDismissed: root.errorKey = ""
        }

        Row {
          spacing: Commons.Style.space(8)

          Button {
            text: root.tr("action.add")
            busy: root.pending
            variant: "primary"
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
      visible: !root.showAddForm && (!root.service || !root.service.subscriptions || root.service.subscriptions.length === 0)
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
          text: "󰌹"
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
          text: root.loading ? root.tr("subscriptions.loading") : !root.service || root.loadFailed ? root.tr("state.unavailable") : root.tr("subscriptions.empty")
          color: Commons.Color.popups.text
          font.family: Commons.Style.font.family
          font.pixelSize: Commons.Style.font.bodySmall
        }
      }
    }

    Repeater {
      model: root.service && !root.showAddForm ? root.service.subscriptions : []

      Ui.BorderSurface {
        id: subscription
        width: column.width
        height: subRow.implicitHeight + Commons.Style.space(20)
        radius: Commons.Style.cornerRadius
        color: Commons.Style.normalFill
        borderSpec: Commons.Border.controlSpec("normal", Commons.Color.popups.text, Commons.Color.accent)

        Column {
          id: subRow
          x: Commons.Style.space(10); y: x
          width: parent.width - x * 2
          spacing: Commons.Style.space(6)
          EntryName {
            id: title
            width: parent.width
            text: root.labels[modelData.id] || ""
          }

          Row {
            width: parent.width
            spacing: Commons.Style.space(8)
            Text {
              textFormat: Text.PlainText
              width: parent.width - actionsCol.width - parent.spacing
              anchors.verticalCenter: parent.verticalCenter
              text: typeof modelData.serverCount === "number" ? root.tr("subscriptions.serversCount", [modelData.serverCount]) : root.tr("subscriptions.countUnknown")
              color: Commons.Color.popups.text
              wrapMode: Text.Wrap
              font.family: Commons.Style.font.family
              font.pixelSize: Commons.Style.font.bodySmall
            }

            Row {
              id: actionsCol
              spacing: Commons.Style.space(12)
              IconButton {
                icon: "󰓦"
                tooltipText: root.tr("action.refresh")
                accessibleLabel: root.tr("action.refreshNamed", [title.text])
                busy: root.refreshing === modelData.id
                enabled: !root.loading && !root.service.busy && !root.service.transportStalled
                onClicked: root.refresh(modelData.id)
              }
              IconButton {
                id: remove
                icon: "󰆴"
                variant: "danger"
                surfaceColor: subscription.color
                enabled: !!root.review && !root.service.busy && !root.service.transportStalled
                tooltipText: root.tr("action.remove")
                accessibleLabel: root.tr("action.removeNamed", [title.text])
                onClicked: root.review.ask("subscription", modelData, title.text, remove)
              }
            }
          }
          Toggle {
            width: parent.width
            label: root.tr("subscriptions.showServers")
            description: root.tr("subscriptions.disableHint")
            accessibleLabel: root.tr("subscriptions.accessibleToggle", [title.text])
            enabled: !root.service.busy && !root.service.transportStalled
            checked: modelData.enabled !== false
            onToggled: function(val) {
              root.completed = ""
              if (root.service) root.service.enableSubscription(modelData.id, val)
            }
          }
          Text {
            objectName: "vpnRefreshResult-" + modelData.id
            width: parent.width
            visible: text.length > 0
            text: root.refreshing === modelData.id ? root.tr("subscriptions.refreshing") :
              root.completed === modelData.id ? root.tr(root.refreshError ? "subscriptions.refreshFailed" : "subscriptions.refreshed") : ""
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            color: Commons.Color.popups.text
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
          }
        }
      }
    }
    Button {
      objectName: "vpnLoadMoreSubscriptions"
      text: root.tr("list.loadMore")
      visible: !root.showAddForm && !!root.service && root.service.subscriptions.length < root.service.subscriptionsTotal
      enabled: !!root.service && !root.service.foregroundPending
      onClicked: root.service.listSubscriptions(root.service.subscriptions.length, 100)
    }
  }
}
