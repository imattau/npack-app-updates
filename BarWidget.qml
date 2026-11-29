import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "case.npack-updates"

  property string checkState: "unknown"
  property string checkOutput: ""
  property string checkError: ""
  property bool popupOpen: false
  property bool autoChecks: setting("autoChecks", true)
  readonly property color foregroundColor: bar ? bar.foreground : Commons.Color.foreground
  readonly property string shellFontFamily: bar ? bar.fontFamily : Style.font.family

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  function persistSettings(values) {
    var entry = { id: root.moduleName }
    for (var key in root.settings) if (key !== "id") entry[key] = root.settings[key]
    for (var next in values) {
      if (values[next] === undefined) delete entry[next]
      else entry[next] = values[next]
    }
    root.settings = entry
    if (root.bar && root.bar.shell && typeof root.bar.shell.updateEntryInline === "function")
      root.bar.shell.updateEntryInline(root.moduleName, entry)
  }

  function refresh() {
    if (checkProcess.running) return
    checkOutput = ""
    checkError = ""
    checkState = "checking"
    checkProcess.running = true
  }

  function errorDetail() {
    var detail = String(checkError || checkOutput || "").trim()
    if (!detail) return strings.t("errorNoDetails")
    var lines = detail.split(/\r?\n/)
    return lines[lines.length - 1].replace(/^Error:\s*/i, "")
  }

  function openNpack() {
    popupOpen = false
    if (!guiProcess.running) guiProcess.running = true
  }

  function tooltipText() {
    if (checkState === "checking") return strings.t("tooltipChecking")
    if (checkState === "updates") return strings.t("tooltipUpdates")
    if (checkState === "current") return strings.t("tooltipCurrent")
    if (checkState === "error") return strings.t("tooltipError")
    return strings.t("tooltipUnknown")
  }

  function statusHeadline() {
    if (checkState === "checking") return strings.t("heroChecking")
    if (checkState === "updates") return strings.t("heroUpdates")
    if (checkState === "current") return strings.t("heroCurrent")
    if (checkState === "error") return strings.t("heroError")
    return strings.t("heroUnknown")
  }

  function statusDetail() {
    if (checkState === "checking") return strings.t("badgeChecking")
    if (checkState === "updates") return strings.t("badgeUpdates")
    if (checkState === "current") return strings.t("badgeCurrent")
    if (checkState === "error") return strings.t("badgeError")
    return strings.t("badgeUnknown")
  }

  function statusIcon() {
    if (checkState === "checking") return "󰑐"
    if (checkState === "updates") return "󰏖"
    if (checkState === "current") return "󰄬"
    if (checkState === "error") return "󰅚"
    return "󰏖"
  }

  function statusColor() {
    if (checkState === "error") return Commons.Color.urgent
    if (checkState === "updates" || checkState === "checking") return Commons.Color.accent
    return Qt.darker(root.foregroundColor, 1.35)
  }

  function toggleAutoChecks() {
    var next = !autoChecks
    autoChecks = next
    persistSettings({ autoChecks: next })
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Timer {
    interval: 21600000
    repeat: true
    running: root.autoChecks
    triggeredOnStart: true
    onTriggered: root.refresh()
  }

  Process {
    id: checkProcess
    command: ["bash", "-c", "timeout 45s npack update --check --user"]
    stdout: StdioCollector {
      id: checkStdout
      waitForEnd: true
      onStreamFinished: root.checkOutput = String(text || "").slice(0, 16384)
    }
    stderr: StdioCollector {
      id: checkStderr
      waitForEnd: true
      onStreamFinished: root.checkError = String(text || "").slice(0, 16384)
    }
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        root.checkState = "error"
        return
      }
      var output = String(checkStdout.text || root.checkOutput || "").toLowerCase()
      root.checkState = output.indexOf("update(s) available") !== -1 ? "updates" : "current"
    }
  }

  Process {
    id: guiProcess
    command: ["npack-gui"]
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.statusIcon()
    slotSize: Style.bar.statusSlot
    tooltipText: root.tooltipText()
    active: root.checkState === "updates" || root.checkState === "error"
    useActiveColor: active
    activeColor: root.checkState === "error" ? Commons.Color.urgent : Commons.Color.accent
    onPressed: root.popupOpen = !root.popupOpen
  }

  PopupCard {
    id: popup
    anchorItem: button
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(340))
    contentHeight: popup.fittedContentHeight(contentColumn.implicitHeight)

    Column {
      id: contentColumn
      anchors.fill: parent
      spacing: Style.space(14)

      Row {
        spacing: Style.space(10)
        width: parent.width
        height: Style.space(46)

        BorderSurface {
          width: height
          height: parent.height
          radius: Style.cornerRadius
          color: Style.normalFillFor(root.foregroundColor, Commons.Color.accent)
          borderSpec: Border.controlSpec("normal", root.foregroundColor, Commons.Color.accent)

          Text {
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: "󰏖"
            color: Commons.Color.accent
            font.family: root.shellFontFamily
            font.pixelSize: Style.font.display
          }
        }

        Column {
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(2)

          Text {
            textFormat: Text.PlainText
            text: strings.t("title")
            color: root.foregroundColor
            font.family: root.shellFontFamily
            font.pixelSize: Style.font.subtitle
            font.bold: true
          }

          Text {
            textFormat: Text.PlainText
            text: strings.t("subtitle")
            color: Qt.darker(root.foregroundColor, 1.35)
            font.family: root.shellFontFamily
            font.pixelSize: Style.font.caption
          }
        }
      }

      BorderSurface {
        id: statusCard
        width: contentColumn.width
        height: statusHero.implicitHeight + Style.space(24)
        radius: Style.cornerRadius
        color: Style.normalFillFor(root.foregroundColor, root.statusColor())
        borderSpec: Border.controlSpec("normal", root.foregroundColor, root.statusColor())
        padding: Style.space(12)

        PanelHero {
          id: statusHero
          anchors.fill: parent
          anchors.margins: statusCard.padding
          iconComponent: Component {
            BorderSurface {
              width: Style.space(48)
              height: Style.space(48)
              implicitWidth: width
              implicitHeight: height
              radius: Style.cornerRadius
              color: Style.selectedFillFor(root.foregroundColor, root.statusColor())
              borderSpec: Border.controlSpec("selected", root.foregroundColor, root.statusColor())
              Text {
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: root.statusIcon()
                color: root.statusColor()
                font.family: root.shellFontFamily
                font.pixelSize: Style.font.display
              }
            }
          }
          title: root.statusHeadline()
          meta: strings.t("heroMeta")
          detail: root.statusDetail()
          + (root.checkState === "error" ? " · " + root.errorDetail() : "")
          foreground: root.foregroundColor
        }
      }

      Row {
        spacing: Style.space(10)
        width: contentColumn.width

        Button {
          width: Math.floor((parent.width - parent.spacing) * 0.62)
          text: strings.t("reviewUpdates")
          iconText: "󰏖"
          foreground: root.foregroundColor
          accent: Commons.Color.accent
          active: true
          horizontalPadding: Style.space(12)
          verticalPadding: Style.space(9)
          onClicked: root.openNpack()
        }

        Button {
          width: parent.width - parent.children[0].width - parent.spacing
          text: checkProcess.running ? strings.t("checkingButton") : strings.t("checkNow")
          iconText: "󰑐"
          foreground: root.foregroundColor
          enabled: !checkProcess.running
          horizontalPadding: Style.space(10)
          verticalPadding: Style.space(9)
          onClicked: root.refresh()
        }
      }

      Rectangle {
        width: contentColumn.width
        height: 1
        color: Qt.rgba(root.foregroundColor.r, root.foregroundColor.g, root.foregroundColor.b, 0.12)
      }

      Row {
        width: contentColumn.width
        spacing: Style.space(10)

        Column {
          spacing: Style.space(2)

          Text {
            textFormat: Text.PlainText
            text: strings.t("automaticChecks")
            color: root.foregroundColor
            font.family: root.shellFontFamily
            font.pixelSize: Style.font.bodySmall
            font.bold: true
          }

          Text {
            textFormat: Text.PlainText
            text: root.autoChecks ? strings.t("automaticChecksOn") : strings.t("automaticChecksOff")
            color: Qt.darker(root.foregroundColor, 1.35)
            font.family: root.shellFontFamily
            font.pixelSize: Style.font.caption
          }
        }

        Item { width: Math.max(0, contentColumn.width - parent.children[0].implicitWidth - autoSwitch.implicitWidth - parent.spacing); height: 1 }

        ToggleSwitch {
          id: autoSwitch
          checked: root.autoChecks
          foreground: root.foregroundColor
          accent: Commons.Color.accent
          onToggled: root.toggleAutoChecks()
        }
      }
    }
  }
}
