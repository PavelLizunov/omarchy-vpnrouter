import QtQuick
import qs.Commons as Commons
import "../lib/Focus.js" as Focus
import "../lib/I18n.js" as I18n

Item {
  id: root
  objectName: "vpnRulesView"
  property var service: null
  property int i18nRevision: service ? service.i18nRevision : 0
  property string selectedPriority: "toggles_first"
  property var original: null
  readonly property bool dirty: !!original && (original.text !== rulesTextEdit.text || original.priority !== selectedPriority)
  readonly property bool loaded: !!(service && service.rulesRevision && service.rulesRevision === service.revision)
  readonly property bool changedElsewhere: !!(original && loaded &&
    (original.text !== service.rules.text || original.priority !== service.rules.priority))
  readonly property bool canWrite: loaded && !changedElsewhere && !pending && !service.transportStalled
  property bool importing: false
  property string importExportFormat: "json"
  property string statusNotice: ""
  property var noticeArgs: []
  property bool noticeError: false
  readonly property bool editorProblem: !changedElsewhere && noticeError &&
    ["rules.invalid", "rules.fields", "rules.action", "rules.long", "rules.invalidImport"].indexOf(statusNotice) >= 0
  property bool pending: false
  property string exportedText: ""

  function tr(key, args) {
    var _ = i18nRevision
    return root.service && typeof root.service.tr === "function" ? root.service.tr(key, args) : I18n.t(key, args)
  }

  function resetDraft() {
    if (!root.service || !root.service.rules) return
    root.original = root.service.rules
    rulesTextEdit.text = root.original.text
    root.selectedPriority = root.original.priority
    root.statusNotice = ""
    root.noticeError = false
  }
  Component.onCompleted: if (loaded) resetDraft()

  Connections {
    target: root.service
    function onRulesChanged() {
      if (root.pending) return
      if (!root.dirty || (root.service.rules.text === rulesTextEdit.text && root.service.rules.priority === root.selectedPriority)) root.resetDraft()
    }
  }

  // The protocol reports invalid_argument without a line. Only explain
  // unambiguous syntax after the backend rejects this exact draft.
  function explainRejection(text) {
    if (text.length > 256 * 1024) return { key: "rules.long" }
    var lines = text.split(/\r\n?|\n/)
    for (var i = 0; i < lines.length; ++i) {
      var line = lines[i].trim()
      if (!line || line[0] === "#") continue
      line = line.replace(/^!\s*/, "").replace(/\s#.*/, "")
      var fields = /^(\S+)\s+\S+\s+\S/.exec(line)
      if (!fields) return { key: "rules.fields", line: i + 1 }
      if (!/^(direct|proxy|block)$/i.test(fields[1])) return { key: "rules.action", line: i + 1 }
    }
    return { key: "rules.invalid" }
  }

  function failure(err, submittedText) {
    root.pending = false
    root.noticeError = true
    root.noticeArgs = []
    if (err && err.code === "rules_readback_failed") root.statusNotice = "rules.readbackFailed"
    else if (err && err.code === "conflict") root.statusNotice = "error.conflict"
    else if (err && err.code === "invalid_argument" && root.importing) root.statusNotice = "rules.invalidImport"
    else if (err && err.code === "invalid_argument" && submittedText === rulesTextEdit.text) {
      var reason = root.explainRejection(submittedText)
      root.noticeArgs = reason.line ? [reason.line] : []
      root.statusNotice = reason.key
    }
    else root.statusNotice = "form.failed"
  }

  function save() {
    if (!root.canWrite) return
    root.importing = false
    root.pending = true; root.noticeError = false; root.statusNotice = "operation.pending"
    var submittedText = rulesTextEdit.text
    root.service.setRules(submittedText, root.selectedPriority, function() {
      root.resetDraft()
      root.pending = false; root.statusNotice = "rules.saved"
    }, function(err) { root.failure(err, submittedText) })
  }

  function importText() {
    if (!root.canWrite) return
    root.importing = true
    if (!rulesTextEdit.text.trim()) { root.noticeError = true; root.statusNotice = "form.required"; return }
    root.pending = true; root.noticeError = false; root.statusNotice = "operation.pending"
    var priority = root.selectedPriority
    root.service.importRules(rulesTextEdit.text, root.importExportFormat, function() {
      root.resetDraft()
      // The import command replaces the text only. Keep the priority draft.
      root.selectedPriority = priority
      root.pending = false; root.statusNotice = "rules.importedSuccess"
    }, root.failure)
  }

  function exportText() {
    if (!root.service || root.pending) return
    feedback.reveal()
    root.exportedText = ""
    root.importing = false
    root.pending = true; root.noticeError = false; root.statusNotice = "operation.pending"
    var format = root.importExportFormat
    root.service.exportRules(format, function(text) {
      root.pending = false; root.exportedText = text
      root.noticeArgs = [format.toUpperCase()]; root.statusNotice = "rules.exportReady"
    }, root.failure)
  }

  implicitWidth: parent ? parent.width : Commons.Style.space(480)
  implicitHeight: column.implicitHeight

  Column {
    id: column
    width: parent.width
    spacing: Commons.Style.space(10)
    Notice {
      id: feedback
      width: parent.width
      text: root.changedElsewhere ? root.tr("rules.externalChange") : root.editorProblem ? ""
        : root.statusNotice ? root.tr(root.statusNotice, root.noticeArgs)
        : !root.loaded && root.service && !root.service.rulesRead ? root.tr("rules.loadFailed") : ""
      error: root.noticeError
      dismissLabel: root.tr("action.dismiss")
      dismissible: !root.pending && !root.changedElsewhere && (root.loaded || !!root.statusNotice)
      onDismissed: root.statusNotice = ""
    }
    Button {
      visible: root.changedElsewhere || !root.loaded && !!root.service && !root.service.rulesRead
      enabled: !root.pending && !root.service.transportStalled
      text: root.tr(root.changedElsewhere ? "settings.discardDraft" : "action.refresh")
      onClicked: {
        if (root.changedElsewhere) root.resetDraft()
        else root.service.getRules()
      }
    }
    Text {
      width: parent.width
      textFormat: Text.PlainText
      text: root.tr("rules.priority")
      color: Commons.Color.popups.text
      font.family: Commons.Style.font.family
      font.pixelSize: Commons.Style.font.title
    }
    Choice {
      width: parent.width
      id: priorityChoice
      objectName: "vpnRulesPriority"
      label: root.tr("rules.priority")
      enabled: root.canWrite
      value: root.selectedPriority
      options: [{value:"toggles_first",label:root.tr("rules.priority.toggles_first")},
                {value:"custom_first",label:root.tr("rules.priority.custom_first")}]
      onChanged: function(value) { root.selectedPriority = value }
      onActiveFocusChanged: if (activeFocus) Qt.callLater(function() { Focus.reveal(priorityChoice) })
    }
    Text {
      width: parent.width
      wrapMode: Text.Wrap
      textFormat: Text.PlainText
      text: root.tr("rules.textLabel")
      color: Commons.Color.popups.text
      font.family: Commons.Style.font.family
      font.pixelSize: Commons.Style.font.bodySmall
    }
    Editor {
      id: rulesTextEdit
      objectName: "vpnRulesEditor"
      width: parent.width
      height: Commons.Style.space(140)
      enabled: !root.pending
      readOnly: !root.canWrite
      label: root.tr("rules.textLabel")
      onTextChanged: if (!root.pending) root.statusNotice = ""
      onSubmitted: root.save()
    }
    Notice {
      objectName: "vpnRuleIssue"
      width: parent.width
      text: root.editorProblem ? root.tr(root.statusNotice, root.noticeArgs) : ""
      error: true
      errorField: rulesTextEdit
      dismissLabel: root.tr("action.dismiss")
      onDismissed: root.statusNotice = ""
    }
    Flow {
      width: parent.width
      spacing: Commons.Style.space(8)
      Button {
        text: root.tr("rules.saveBtn")
        variant: "primary"
        enabled: root.canWrite
        onClicked: root.save()
      }
      Text {
        visible: rulesTextEdit.totalLines > 1
        height: Commons.Style.spacing.controlHeight
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
        text: root.tr("editor.position", [rulesTextEdit.lineNumber, rulesTextEdit.totalLines])
        color: Commons.Color.popups.text
        font.family: Commons.Style.font.family
        font.pixelSize: Commons.Style.font.bodySmall
      }
    }
    Text {
      width: parent.width
      wrapMode: Text.Wrap
      textFormat: Text.PlainText
      text: root.tr("rules.format")
      color: Commons.Color.popups.text
      font.family: Commons.Style.font.family
      font.pixelSize: Commons.Style.font.body
    }
    Choice {
      width: parent.width
      id: formatChoice
      objectName: "vpnRulesFormat"
      label: root.tr("rules.format")
      enabled: !root.pending
      value: root.importExportFormat
      options: [{value:"json",label:"JSON"},{value:"csv",label:"CSV"},{value:"singbox",label:"sing-box"}]
      onChanged: function(value) {
        root.importExportFormat = value
        root.exportedText = ""
        root.statusNotice = ""
      }
      onActiveFocusChanged: if (activeFocus) Qt.callLater(function() { Focus.reveal(formatChoice) })
    }
    Text {
      width: parent.width
      wrapMode: Text.Wrap
      textFormat: Text.PlainText
      text: root.tr("rules.importHint")
      color: Commons.Color.popups.text
      font.family: Commons.Style.font.family
      font.pixelSize: Commons.Style.font.bodySmall
    }
    Flow {
      width: parent.width
      spacing: Commons.Style.space(8)
      Button {
        text: root.tr("rules.importBtn")
        enabled: root.canWrite
        onClicked: root.importText()
      }
      Button {
        text: root.tr("rules.exportBtn")
        enabled: root.loaded && !root.pending && !root.service.transportStalled
        tooltipText: root.dirty ? root.tr("rules.draftChanged") : ""
        onClicked: root.exportText()
      }
    }
    Editor {
      objectName: "vpnRulesExport"
      visible: root.exportedText !== ""
      width: parent.width
      height: Commons.Style.space(110)
      text: root.exportedText
      readOnly: true
      label: root.tr("rules.exportBtn")
    }
  }
}
