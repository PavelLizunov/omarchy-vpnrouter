import QtQuick
import "../lib/Model.js" as Model
import qs.Ui as Ui
import qs.Commons as Commons
import "../lib/I18n.js" as I18n

Item {
  id: root
  objectName: "vpnCustomConfigView"

  property var service: null
  property var review: null
  readonly property var labels: {
    var _ = root.i18nRevision
    return Model.entryLabels(root.service ? root.service.customConfigs : [], "custom.title", ({t: root.tr}))
  }
  readonly property bool loading: !!service && ["custom.list"].indexOf(service.activeOperation) !== -1
  readonly property bool loadFailed: !!service && !!service.lastError && ["custom.list"].indexOf(service.lastErrorMethod) !== -1
  property int i18nRevision: service ? service.i18nRevision : 0
  property bool showImportForm: false
  property bool pending: false
  property string noticeKey: ""
  property bool noticeError: false
  property int editVersion: 0
  property int issueLine: 0
  property bool nameError: false
  property string importName: ""
  readonly property bool current: !!(service && service.customRevision && service.customRevision === service.revision)
  function changed() {
    root.editVersion++
    if (root.pending) return
    root.noticeKey = ""
    root.issueLine = 0
    root.nameError = false
  }

  function tr(key, args) {
    var _ = i18nRevision
    return root.service && typeof root.service.tr === "function" ? root.service.tr(key, args) : I18n.t(key, args)
  }

  function restoreEntryFocus() {
    Qt.callLater(function() { if (root.visible) importToggle.forceActiveFocus() })
  }

  function cancelForm() {
    if (root.pending) return
    customNameInput.clear(); customTextArea.text = ""
    root.noticeKey = ""; root.showImportForm = false
    root.restoreEntryFocus()
  }

  function submit() {
    if (!root.service || root.pending || !root.current) return
    root.noticeError = true
    root.issueLine = 0
    var name = customNameInput.text.trim()
    var text = customTextArea.text.trim()
    root.nameError = !name
    if (!text || !name) { root.noticeKey = "form.required"; return }
    if (name.length > 128 || /[\/\u0000-\u001f]/.test(name)) {
      root.nameError = true; root.noticeKey = "custom.invalidName"; return
    }
    if (text.length > 262144) { root.noticeKey = "form.tooLarge"; return }
    try {
      var config = JSON.parse(text)
      if (!config || typeof config !== "object" || Array.isArray(config)) throw new Error("object required")
    } catch (e) {
      root.issueLine = Model.jsonIssueLine(customTextArea.text)
      root.noticeKey = "custom.invalidJson"
      return
    }
    var key = name.toLowerCase(), existing = null
    for (var item of root.service.customConfigs) {
      // The Linux backend maps '/' to '_' in the stored filename.
      var stored = item.name.toLowerCase()
      if (stored.replace(/[\/\u0000]/g, "_") !== key) continue
      if (stored !== key || existing) {
        root.nameError = true; root.noticeKey = "custom.nameConflict"; return
      }
      existing = item
    }
    root.importName = existing ? existing.name : name
    root.noticeKey = ""
    if (existing) {
      root.review.ask("replace", existing, root.labels[existing.id], importSubmit, root)
      return
    }
    root.saveImport()
  }

  function saveImport() {
    if (root.pending || !root.current) return
    root.pending = true; root.noticeError = false; root.noticeKey = "operation.pending"
    root.service.importCustom(root.importName, customTextArea.text.trim(), function() {
      customNameInput.clear(); customTextArea.text = ""; root.showImportForm = false
      root.pending = false; root.noticeKey = "custom.imported"
      root.restoreEntryFocus()
    }, function(err) {
      root.pending = false; root.noticeError = true
      root.noticeKey = err && err.code === "invalid_argument" ? "custom.invalidConfig"
        : err && err.code === "format_error" ? "form.tooLarge" : "form.failed"
    })
  }

  implicitWidth: parent ? parent.width : Commons.Style.space(480)
  implicitHeight: column.implicitHeight

  Column {
    id: column
    width: parent.width
    spacing: Commons.Style.space(10)

    Row {
      visible: !root.showImportForm
      width: parent.width
      spacing: Commons.Style.space(8)

      Button {
        id: importToggle
        enabled: !root.pending && root.current
        text: "+ " + root.tr("custom.addTitle")
        variant: "primary"
        onClicked: {
          root.noticeKey = ""; root.showImportForm = true
          Qt.callLater(function() { customNameInput.focusInput() })
        }
      }
    }

    Notice {
      id: feedback
      width: parent.width
      text: !root.showImportForm && root.noticeKey ? root.tr(root.noticeKey) : ""
      error: root.noticeError
      dismissLabel: root.tr("action.dismiss")
      dismissible: !root.pending
      onDismissed: root.noticeKey = ""
    }

    Button {
      visible: !!root.service && !root.current && !root.loading && !root.pending
      text: root.tr("action.refresh")
      onClicked: root.service.listCustom()
    }

    // Collapsible Import Form
    Ui.BorderSurface {
      visible: root.showImportForm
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
          text: root.tr("custom.addTitle")
          color: Commons.Color.popups.text
          font.family: Commons.Style.font.family
          font.pixelSize: Commons.Style.font.title
        }

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: root.tr("custom.nameLabel")
          wrapMode: Text.WordWrap
          color: Commons.Color.popups.text
          font.family: Commons.Style.font.family
          font.pixelSize: Commons.Style.font.caption
        }
        TextField {
          id: customNameInput
          onTextChanged: root.changed()
          enabled: !root.pending
          width: parent.width
          placeholderText: root.tr("custom.nameLabel")
          onAccepted: customTextArea.forceActiveFocus()
        }

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: root.tr("custom.jsonLabel")
          color: Commons.Color.popups.text
          font.family: Commons.Style.font.family
          font.pixelSize: Commons.Style.font.caption
        }
        Editor {
          id: customTextArea
          onTextChanged: root.changed()
          objectName: "vpnCustomJson"
          width: parent.width
          height: Commons.Style.space(110)
          enabled: !root.pending
          label: root.tr("custom.jsonLabel")
          placeholderText: root.tr("custom.jsonLabel")
          onSubmitted: root.submit()
        }

        Notice {
          width: parent.width
          text: root.noticeKey ? root.tr(root.noticeKey) : ""
          error: root.noticeError
          errorField: root.nameError ? customNameInput : customTextArea
          dismissLabel: root.tr("action.dismiss")
          dismissible: !root.pending
          onDismissed: { root.noticeKey = ""; root.issueLine = 0 }
        }
        Text {
          visible: root.issueLine > 0
          width: parent.width
          text: root.tr("custom.unbalanced", [root.issueLine])
          textFormat: Text.PlainText
          wrapMode: Text.Wrap
          color: Commons.Color.popups.text
          font.family: Commons.Style.font.family
          font.pixelSize: Commons.Style.font.bodySmall
        }
        Row {
          spacing: Commons.Style.space(8)

          Button {
            id: importSubmit
            text: root.tr("action.import")
            variant: "primary"
            busy: root.pending
            enabled: !root.pending && root.current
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
      visible: !root.showImportForm && (!root.service || !root.service.customConfigs || root.service.customConfigs.length === 0)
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
          text: "󰘦"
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
          text: root.loading ? root.tr("custom.loading") : !root.service || root.loadFailed ? root.tr("state.unavailable") : root.tr("custom.empty")
          color: Commons.Color.popups.text
          font.family: Commons.Style.font.family
          font.pixelSize: Commons.Style.font.bodySmall
        }
      }
    }

    // Custom configs list
    Repeater {
      model: root.service && !root.showImportForm ? root.service.customConfigs : []

      Ui.CursorSurface {
        id: entry
        objectName: "vpnEntry-custom-" + modelData.id
        width: column.width
        height: content.implicitHeight + Commons.Style.space(20)
        radius: Commons.Style.cornerRadius
        current: modelData.selected === true
        hasCursor: nameMouse.containsMouse || choose.activeFocus
        foreground: Commons.Color.popups.text

        function select() {
          if (choose.enabled && root.service) root.service.selectCustom(modelData.id)
        }

        Grid {
          id: content
          x: Commons.Style.space(10); y: x
          width: parent.width - x * 2
          columnSpacing: Commons.Style.space(10)
          rowSpacing: Commons.Style.space(6)
          columns: title.implicitWidth + commands.implicitWidth + columnSpacing <= width ? 2 : 1

          Item {
            width: content.columns === 1 ? content.width : content.width - commands.implicitWidth - content.columnSpacing
            height: content.columns === 1 ? title.implicitHeight : Math.max(commands.implicitHeight, title.implicitHeight)
            EntryName {
              id: title
              width: parent.width
              anchors.verticalCenter: parent.verticalCenter
              text: root.labels[modelData.id] || ""
            }
            MouseArea {
              id: nameMouse
              anchors.fill: parent
              enabled: choose.enabled
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: entry.select()
            }
          }
          Row {
            id: commands
            spacing: Commons.Style.space(12)
            Item {
              visible: entry.current
              width: selected.implicitWidth
              height: Commons.Style.spacing.controlHeight
              EntryName {
                id: selected
                anchors.verticalCenter: parent.verticalCenter
                text: root.tr("custom.active")
                font.pixelSize: Commons.Style.font.bodySmall
              }
            }
            Button {
              id: choose
              visible: !entry.current
              enabled: visible && !!root.service && !root.service.busy && !root.service.transportStalled
              text: root.tr("custom.activate")
              accessibleLabel: root.tr("action.selectNamed", [title.text])
              onClicked: entry.select()
            }
            IconButton {
              id: remove
              icon: "󰆴"
              variant: "danger"
              surfaceColor: entry.color
              enabled: !!root.review && !root.pending && !root.service.busy && !root.service.transportStalled
              tooltipText: root.tr("action.remove")
              accessibleLabel: root.tr("action.removeNamed", [title.text])
              onClicked: root.review.ask("custom", modelData, title.text, remove)
            }
          }
        }
      }
    }
  }
}
