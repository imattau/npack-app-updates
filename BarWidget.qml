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
  property int lastExitCode: 0
  property int retryAttempts: 0
  property bool popupOpen: false
  property bool autoChecks: setting("autoChecks", true)
  readonly property bool checking: checkState === "checking" || checkProcess.running
  readonly property color foregroundColor: bar ? bar.foreground : Commons.Color.foreground
  readonly property string shellFontFamily: bar ? bar.fontFamily : Style.font.family

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  function close() {
    popupOpen = false
  }

  function peers() {
    var items = bar && typeof bar.moduleWidgets === "function"
      ? bar.moduleWidgets(moduleName) : []
    return items && items.length > 0 ? items : [root]
  }

  function primaryPeer() {
    return peers()[0] || root
  }

  function isPrimaryPeer() {
    return primaryPeer() === root
  }

  function applyCheckState(state, output, error, exitCode) {
    checkState = state
    checkOutput = output
    checkError = error
    lastExitCode = exitCode
  }

  function broadcastCheckState(state, output, error, exitCode) {
    var items = peers()
    for (var i = 0; i < items.length; i++) {
      if (items[i] && typeof items[i].applyCheckState === "function")
        items[i].applyCheckState(state, output, error, exitCode)
    }
  }

  function syncFromPrimary() {
    var primary = primaryPeer()
    if (!primary || primary === root) return
    if (primary.checkState !== "unknown")
      applyCheckState(primary.checkState, primary.checkOutput, primary.checkError, primary.lastExitCode)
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
    var primary = primaryPeer()
    if (primary !== root && typeof primary.runCheck === "function") {
      primary.runCheck(true)
      return
    }
    runCheck(true)
  }

  function runCheck(manual) {
    if (checkProcess.running) return
    retryTimer.stop()
    if (manual) retryAttempts = 0
    broadcastCheckState("checking", "", "", 0)
    checkProcess.running = true
  }

  function scheduleRetry() {
    if (!root.autoChecks || !isPrimaryPeer()) return
    var delays = [20000, 60000, 180000]
    if (retryAttempts >= delays.length) return
    retryTimer.interval = delays[retryAttempts]
    retryAttempts += 1
    retryTimer.restart()
  }

  function errorDetail() {
    if (lastExitCode === 124) return strings.t("errorTimeout")
    if (lastExitCode === 127) return strings.t("errorMissing")
    var detail = String(checkError || "").trim()
    if (!detail) return strings.t("errorNoDetails")
    var lines = detail.split(/\r?\n/)
    var lastLine = ""
    for (var i = lines.length - 1; i >= 0; i--) {
      var trimmed = lines[i].trim()
      if (trimmed) { lastLine = trimmed; break }
    }
    if (!lastLine) return strings.t("errorNoDetails")
    return lastLine.replace(/^Error:\s*/i, "").slice(0, 200)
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
    var items = peers()
    for (var i = 0; i < items.length; i++) {
      if (items[i]) items[i].autoChecks = next
    }
    if (!next) retryTimer.stop()
    persistSettings({ autoChecks: next })
  }

  onBarChanged: {
    if (bar) syncFromPrimary()
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Timer {
    id: startupTimer
    interval: 1500
    repeat: false
    running: root.autoChecks
    onTriggered: {
      if (root.isPrimaryPeer()) root.runCheck(false)
      else root.syncFromPrimary()
    }
  }

  Timer {
    id: periodicTimer
    interval: 21600000
    repeat: true
    running: root.autoChecks
    onTriggered: {
      if (root.isPrimaryPeer()) root.runCheck(false)
    }
  }

  Timer {
    id: retryTimer
    repeat: false
    onTriggered: {
      if (root.autoChecks && root.isPrimaryPeer()) root.runCheck(false)
    }
  }

  Process {
    id: checkProcess
    command: ["bash", "-c", "timeout 120s npack update --check --user"]
    stdout: StdioCollector {
      id: checkStdout
      waitForEnd: true
      onStreamFinished: {
        var out = String(text || "").slice(0, 16384)
        root.checkOutput = out
        if (!checkProcess.running && root.lastExitCode === 0 && root.checkState !== "unknown" && root.checkState !== "checking") {
          var nextState = out.toLowerCase().indexOf("update(s) available") !== -1 ? "updates" : "current"
          root.broadcastCheckState(nextState, out, root.checkError, 0)
        }
      }
    }
    stderr: StdioCollector {
      id: checkStderr
      waitForEnd: true
      onStreamFinished: {
        var err = String(text || "").slice(0, 16384)
        root.checkError = err
        if (!checkProcess.running && root.checkState === "error") {
          root.broadcastCheckState("error", root.checkOutput, err, root.lastExitCode)
        }
      }
    }
    onExited: function(exitCode) {
      var out = String(checkStdout.text || root.checkOutput || "").slice(0, 16384)
      var err = String(checkStderr.text || root.checkError || "").slice(0, 16384)
      if (exitCode !== 0) {
        root.broadcastCheckState("error", out, err, exitCode)
        root.scheduleRetry()
        return
      }
      root.retryAttempts = 0
      retryTimer.stop()
      var nextState = out.toLowerCase().indexOf("update(s) available") !== -1 ? "updates" : "current"
      root.broadcastCheckState(nextState, out, err, 0)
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
          text: root.checking ? strings.t("checkingButton") : strings.t("checkNow")
          iconText: "󰑐"
          iconSpinning: root.checking
          foreground: root.foregroundColor
          enabled: !root.checking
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
