pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import qs.Ui as Ui
import qs.Commons as Commons
import "../lib/Focus.js" as Focus
import "../lib/I18n.js" as I18n

Ui.BorderSurface {
  id: root
  property string text: ""
  property bool error: false
  property Item errorField: null
  property string dismissLabel: ""
  property bool dismissible: !!dismissLabel
  // The shared panel notice also inherits the service without changing its host.
  property var service: {
    var owner = parent
    while (owner && owner.service === undefined) owner = owner.parent
    return owner ? owner.service : null
  }
  property int i18nRevision: service ? service.i18nRevision : 0
  property bool detailsOnly: false
  property string showDetailsLabel: root.tr("action.showDetails")
  property string hideDetailsLabel: root.tr("action.hideDetails")
  property bool expanded: false
  property bool autoExpand: false
  property real detailsHeightLimit: Commons.Style.space(160)
  onAutoExpandChanged: if (autoExpand && text) expanded = true
  readonly property bool hasDetails: detailsOnly || (error && (text.length > 180 || text.indexOf("\n") !== -1))
  signal dismissed()
  visible: text.length > 0
  function tr(key, args) {
    var _ = i18nRevision
    return root.service && typeof root.service.tr === "function" ? root.service.tr(key, args) : I18n.t(key, args)
  }
  function reveal() {
    Qt.callLater(function() {
      if (!root.text || !root.visible || root.detailsOnly) return
      if (root.error && root.errorField && root.errorField.visible && root.errorField.enabled) {
        if (typeof root.errorField.focusInput === "function") root.errorField.focusInput()
        else root.errorField.forceActiveFocus()
      } else if (root.error) message.forceActiveFocus()
      Focus.reveal(root, true)
    })
  }
  onTextChanged: { expanded = autoExpand; root.reveal() }
  implicitHeight: content.implicitHeight + Commons.Style.space(12)
  color: Commons.Style.normalFill
  radius: Commons.Style.cornerRadius
  borderSpec: Commons.Border.controlSpec(message.activeFocus ? "focus" : "normal", error ? Commons.Color.urgent : Commons.Color.popups.text, Commons.Color.accent)
  Column {
    id: content
    x: Commons.Style.space(8); y: Commons.Style.space(6)
    width: parent.width - Commons.Style.space(16)
    spacing: Commons.Style.space(6)
    Item {
      visible: !root.detailsOnly
      width: parent.width
      height: Math.max(message.implicitHeight, dismiss.visible ? dismiss.implicitHeight : 0)
      TextEdit {
        id: message
        objectName: "vpnNoticeText"
        onActiveFocusChanged: if (activeFocus) Qt.callLater(function() { Focus.reveal(message) })
        width: parent.width - (dismiss.visible ? dismiss.width + Commons.Style.space(8) : 0)
        height: implicitHeight
        text: root.hasDetails ? root.tr("error.generic") : root.text
        textFormat: TextEdit.PlainText
        readOnly: true
        selectByMouse: true
        selectByKeyboard: true
        activeFocusOnTab: true
        wrapMode: TextEdit.Wrap
        color: Commons.Color.popups.text
        selectionColor: Commons.Color.accent
        selectedTextColor: Commons.Color.popups.background
        font.family: Commons.Style.font.family
        font.pixelSize: Commons.Style.font.bodySmall
      }
      FocusCue { focused: message.activeFocus }
      IconButton {
        id: dismiss
        visible: root.dismissible
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        icon: "󰅖"
        tooltipText: root.dismissLabel
        onClicked: root.dismissed()
      }
    }
    Button {
      id: disclosure
      objectName: "vpnNoticeDisclosure"
      visible: root.hasDetails
      width: parent.width
      icon: root.expanded ? "󰅀" : "󰅂"
      text: root.expanded ? root.hideDetailsLabel : root.showDetailsLabel
      onClicked: root.expanded = !root.expanded
    }
    Flickable {
      id: detailsViewport
      visible: root.hasDetails && root.expanded
      width: parent.width
      height: Math.min(details.implicitHeight, root.detailsHeightLimit)
      clip: true
      contentWidth: width
      contentHeight: details.implicitHeight
      boundsBehavior: Flickable.StopAtBounds
      flickableDirection: Flickable.VerticalFlick
      Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }
      TextEdit {
        id: details
        objectName: "vpnNoticeDetails"
        width: detailsViewport.width - Commons.Style.space(12)
        height: implicitHeight
        text: root.text
        textFormat: TextEdit.PlainText
        readOnly: true
        selectByMouse: true
        selectByKeyboard: true
        activeFocusOnTab: true
        wrapMode: TextEdit.Wrap
        color: Commons.Color.popups.text
        selectionColor: Commons.Color.accent
        selectedTextColor: Commons.Color.popups.background
        font.family: Commons.Style.font.family
        font.pixelSize: Commons.Style.font.bodySmall
        onCursorRectangleChanged: {
          if (!activeFocus) return
          if (cursorRectangle.y < detailsViewport.contentY) detailsViewport.contentY = cursorRectangle.y
          else if (cursorRectangle.y + cursorRectangle.height > detailsViewport.contentY + detailsViewport.height)
            detailsViewport.contentY = cursorRectangle.y + cursorRectangle.height - detailsViewport.height
        }
      }
      FocusCue { focused: details.activeFocus }
    }
  }
}
