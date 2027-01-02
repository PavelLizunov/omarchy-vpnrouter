pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import qs.Ui as Ui
import qs.Commons as Commons

// Use the panel's own overlay. The source row can change while a dialog is open.
Controls.Popup {
  id: root
  property var service: null
  property Item fallback: null
  property Item origin: null
  property bool available: false
  property var request: null
  property int i18nRevision: service ? service.i18nRevision : 0
  readonly property string kind: request ? request.kind : ""
  readonly property bool removing: kind !== "free"
  readonly property bool valid: request !== null && isCurrent()
  function tr(key, args) {
    var _ = i18nRevision
    return root.service ? root.service.tr(key, args) : ""
  }
  function entries(action) {
    if (!root.service) return []
    switch (action) {
      case "free": return root.service.freeServers
      case "replace":
      case "custom": return root.service.customConfigs
      case "server": return root.service.servers
      case "subscription": return root.service.subscriptions
      default: return []
    }
  }
  function signature(row) {
    return JSON.stringify([row.id, row.name, row.selected, row.removable, row.enabled,
      row.serverCount, row.protocol, row.status, row.source])
  }
  function ask(action, entry, label, trigger, editor) {
    if (!root.available || !root.service || !entry || !entry.id || !label || root.visible) return
    var index = entries(action).findIndex(function(item) { return item.id === entry.id })
    if (index < 0) return
    root.origin = trigger
    root.request = {kind: action, id: entry.id, label: label, index: index,
      revision: root.service.revision, signature: signature(entry), owner: root.service,
      editor: editor || null, editVersion: editor ? editor.editVersion : 0}
    root.open()
  }
  function isCurrent() {
    var request = root.request
    if (!root.available || !request || !root.service || root.service !== request.owner ||
        !request.revision || request.revision !== root.service.revision || root.service.transportStalled) return false
    if (request.kind === "replace" && (!request.editor || !request.editor.showImportForm ||
        request.editor.editVersion !== request.editVersion || request.editor.pending)) return false
    var item = entries(request.kind)[request.index]
    return !!item && signature(item) === request.signature &&
      (request.kind !== "server" || item.removable === true) &&
      (request.kind !== "free" || item.status === "verified")
  }
  function accept() {
    if (!root.visible || !root.isCurrent() || root.service.busy || root.service.controlPending) return
    var choice = root.request
    root.request = null
    root.close()
    switch (choice.kind) {
      case "server": choice.owner.removeServer(choice.id); break
      case "replace": choice.editor.saveImport(); break
      case "custom": choice.owner.removeCustom(choice.id); break
      case "subscription": choice.owner.removeSubscription(choice.id); break
      case "free": choice.owner.applyFree(choice.id); break
    }
  }

  anchors.centerIn: parent
  width: Math.min(Commons.Style.space(390), Math.max(0, (parent ? parent.width : 0) - Commons.Style.space(32)))
  padding: Commons.Style.space(16)
  modal: true
  dim: true
  Controls.Overlay.modal: Rectangle {
    color: Commons.Util.alpha(Commons.Color.popups.background, 1 - Commons.Style.selectionFillAlpha)
  }
  focus: true
  closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutside
  onAvailableChanged: if (!available) close()
  onOpened: cancel.forceActiveFocus()
  onClosed: {
    var previous = root.request && root.origin && root.origin.visible && root.origin.enabled ? root.origin : root.fallback
    root.request = null
    root.origin = null
    if (root.available && previous && previous.visible) previous.forceActiveFocus()
  }
  background: Ui.BorderSurface {
    radius: Commons.Style.cornerRadius
    color: Commons.Color.popups.background
    borderSpec: Commons.Border.controlSpec("normal", Commons.Color.popups.text, Commons.Color.accent)
  }
  contentItem: Column {
    spacing: Commons.Style.space(12)
    EntryName {
      objectName: "vpnReviewTitle"
      width: parent.width
      text: root.request ? root.tr("review." + root.kind) : ""
      font.pixelSize: Commons.Style.font.title
    }
    Flickable {
      width: parent.width
      height: Math.min(body.implicitHeight, Math.max(Commons.Style.space(48), (root.parent ? root.parent.height : 0) - Commons.Style.space(204)))
      contentWidth: width
      contentHeight: body.implicitHeight
      boundsBehavior: Flickable.StopAtBounds
      clip: true
      Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }
      onVisibleChanged: if (visible) contentY = 0
      Column {
        id: body
        width: parent.width - Commons.Style.space(10)
        spacing: Commons.Style.space(12)
        EntryName {
          objectName: "vpnReviewName"
          text: root.request ? root.request.label : ""
          width: parent.width
        }
        Text {
          objectName: "vpnReviewHint"
          width: parent.width
          text: !root.request ? "" : root.tr(root.valid ? "review." + root.kind + "Hint" : "review.changed")
          textFormat: Text.PlainText
          wrapMode: Text.Wrap
          color: Commons.Color.popups.text
          font.family: Commons.Style.font.family
          font.pixelSize: Commons.Style.font.body
        }
      }
    }
    Row {
      width: parent.width
      spacing: Commons.Style.space(8)
      Button {
        id: cancel
        objectName: "vpnReviewCancel"
        width: (parent.width - parent.spacing) / 2
        text: root.tr("action.cancel")
        onClicked: root.close()
        KeyNavigation.tab: confirm.enabled ? confirm : cancel
        KeyNavigation.backtab: confirm.enabled ? confirm : cancel
      }
      Button {
        id: confirm
        objectName: "vpnReviewConfirm"
        enabled: root.valid && !root.service.busy && !root.service.controlPending
        width: cancel.width
        text: root.tr(root.kind === "replace" ? "action.replace" : root.removing ? "action.remove" : "free.apply")
        variant: root.removing ? "danger" : "primary"
        onClicked: root.accept()
        KeyNavigation.tab: cancel
        KeyNavigation.backtab: cancel
      }
    }
  }
}
