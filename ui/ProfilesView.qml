import QtQuick
import "../lib/Model.js" as Model
import qs.Ui as Ui
import qs.Commons as Commons
import "../lib/I18n.js" as I18n

Item {
  id: root
  objectName: "vpnProfilesView"

  property var service: null
  readonly property bool multiple: !!root.service && root.service.profiles.filter(function(row) { return row.selected }).length > 1
  readonly property var labels: {
    var _ = root.i18nRevision
    return Model.entryLabels(root.service ? root.service.profiles : [], "profiles.title", ({t: root.tr}))
  }
  readonly property bool loading: !!service && ["profiles.list", "profiles.refresh"].indexOf(service.activeOperation) !== -1
  readonly property bool loadFailed: !!service && !!service.lastError && ["profiles.list", "profiles.refresh"].indexOf(service.lastErrorMethod) !== -1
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

    Row {
      width: parent.width
      spacing: Commons.Style.space(8)

      Button {
        icon: "󰓦"
        busy: root.loading
        text: root.tr("profiles.refresh")
        variant: "primary"
        onClicked: if (root.service) root.service.refreshProfiles()
      }
    }

    // Empty state
    Ui.BorderSurface {
      visible: !root.service || !root.service.profiles || root.service.profiles.length === 0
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
          text: "󰘮"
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
          text: root.loading ? root.tr("profiles.loading") : !root.service || root.loadFailed ? root.tr("state.unavailable") : root.tr("profiles.empty")
          color: Commons.Color.popups.text
          font.family: Commons.Style.font.family
          font.pixelSize: Commons.Style.font.bodySmall
        }
      }
    }

    Text {
      visible: root.multiple
      width: parent.width
      text: root.tr("profiles.selectHint")
      textFormat: Text.PlainText
      wrapMode: Text.Wrap
      color: Commons.Color.popups.text
      font.family: Commons.Style.font.family
      font.pixelSize: Commons.Style.font.bodySmall
    }

    // Profiles list
    Repeater {
      model: root.service ? root.service.profiles : []

      Ui.CursorSurface {
        id: entry
        objectName: "vpnEntry-profiles-" + modelData.id
        width: column.width
        height: content.implicitHeight + Commons.Style.space(20)
        radius: Commons.Style.cornerRadius
        current: modelData.selected === true
        hasCursor: nameMouse.containsMouse || choose.activeFocus
        foreground: Commons.Color.popups.text

        function select() {
          if (choose.enabled && root.service) root.service.selectProfiles([modelData.id])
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
                text: root.tr("profiles.selected")
                font.pixelSize: Commons.Style.font.bodySmall
              }
            }
            Button {
              id: choose
              visible: !entry.current
              enabled: visible && !!root.service && !root.service.busy && !root.service.transportStalled
              text: root.tr("profiles.select")
              accessibleLabel: root.tr("action.selectNamed", [title.text])
              onClicked: entry.select()
            }
          }
        }
      }
    }
  }
}
