import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "io.github.hotwings06.ai-status"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool popupOpen: false
  property bool online: false
  property string stateName: "ready"
  property string statusMessage: ""
  property string appVersion: ""
  property int sessionsTotal: 0
  property int sessionsWorking: 0
  property int sessionsWaiting: 0
  property int pendingPermissions: 0
  property int pendingForms: 0
  property int reconnectDelay: 1000
  property int maxMessageBytes: 65536
  property string socketBuffer: ""

  property string socketPath: ""

  Process {
    id: socketPathProc
    command: ["sh", "-c", "printf %s \"${AI_TRAFFIC_LIGHT_SOCKET:-${XDG_RUNTIME_DIR:-/run/user/$(id -u)}}/ai-traffic-light/status.sock\""]
    stdout: SplitParser {
      onRead: function(line) {
        var value = String(line || "").trim()
        if (value.length > 0) root.socketPath = value
      }
    }
  }

  readonly property color readyColor: "#67e6a2"
  readonly property color workingColor: "#ff6b6b"
  readonly property color waitingColor: "#ffcc66"
  readonly property color offlineColor: Commons.Color.foreground

  readonly property color stateColor: {
    if (!root.online) return root.offlineColor
    if (root.stateName === "working") return root.workingColor
    if (root.stateName === "waiting") return root.waitingColor
    return root.readyColor
  }

  readonly property string stateLabel: {
    if (!root.online) return strings.t("panel.state.offline")
    if (root.stateName === "working") return strings.t("panel.state.working")
    if (root.stateName === "waiting") return strings.t("panel.state.waiting")
    return strings.t("panel.state.ready")
  }

  readonly property string tooltipLabel: {
    var base = strings.t("tooltip.offline")
    if (root.online && root.stateName === "working") base = strings.t("tooltip.working")
    else if (root.online && root.stateName === "waiting") base = strings.t("tooltip.waiting")
    else if (root.online) base = strings.t("tooltip.ready")
    if (root.statusMessage.length > 0) return base + " — " + root.statusMessage
    return base
  }

  function close() {
    root.popupOpen = false
  }

  function toggleDesktopWidget() {
    if (root.bar) root.bar.run("ai-traffic-light toggle")
  }

  function applySnapshot(text) {
    var raw = String(text || "")
    if (raw.length === 0) return
    if (raw.length > root.maxMessageBytes) {
      root.handleProtocolError()
      return
    }

    var obj = null
    try {
      obj = JSON.parse(raw)
    } catch (e) {
      root.handleProtocolError()
      return
    }
    if (!obj || obj.type !== "snapshot") {
      root.handleProtocolError()
      return
    }

    root.online = true
    root.reconnectDelay = 1000
    root.stateName = String(obj.state || "ready")
    root.statusMessage = String(obj.message || "")
    root.appVersion = String(obj.appVersion || "")

    var sessions = obj.sessions || {}
    root.sessionsTotal = Number(sessions.total || 0)
    root.sessionsWorking = Number(sessions.working || 0)
    root.sessionsWaiting = Number(sessions.waiting || 0)

    var pending = obj.pending || {}
    root.pendingPermissions = Number(pending.permissions || 0)
    root.pendingForms = Number(pending.forms || 0)
  }

  function handleProtocolError() {
    root.socketBuffer = ""
    root.markOffline()
    if (statusSocket.connected) {
      statusSocket.connected = false
      return
    }
    root.scheduleReconnect()
  }

  function consumeSocketChunk(chunk) {
    root.socketBuffer += String(chunk || "")
    if (root.socketBuffer.length > root.maxMessageBytes) {
      root.handleProtocolError()
      return
    }

    while (true) {
      var newlineIndex = root.socketBuffer.indexOf("\n")
      if (newlineIndex < 0) {
        if (root.socketBuffer.length > root.maxMessageBytes) root.handleProtocolError()
        return
      }

      var line = root.socketBuffer.slice(0, newlineIndex)
      root.socketBuffer = root.socketBuffer.slice(newlineIndex + 1)

      if (line.length > root.maxMessageBytes) {
        root.handleProtocolError()
        return
      }
      if (line.trim().length > 0) root.applySnapshot(line)
      if (!statusSocket.connected) return
    }
  }

  function markOffline() {
    root.online = false
    root.stateName = "ready"
    root.statusMessage = ""
    root.sessionsTotal = 0
    root.sessionsWorking = 0
    root.sessionsWaiting = 0
    root.pendingPermissions = 0
    root.pendingForms = 0
  }

  function scheduleReconnect() {
    reconnectTimer.interval = root.reconnectDelay
    root.reconnectDelay = Math.min(5000, root.reconnectDelay + 1000)
    reconnectTimer.restart()
  }

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  Socket {
    id: statusSocket
    path: root.socketPath
    connected: root.socketPath.length > 0

    parser: SplitParser {
      splitMarker: ""
      onRead: function(message) {
        root.consumeSocketChunk(message)
      }
    }

    onConnectedChanged: {
      if (statusSocket.connected) {
        root.socketBuffer = ""
        root.reconnectDelay = 1000
      } else {
        root.socketBuffer = ""
        root.markOffline()
        root.scheduleReconnect()
      }
    }
  }

  Timer {
    id: reconnectTimer
    repeat: false
    onTriggered: {
      if (root.socketPath.length > 0 && !statusSocket.connected) statusSocket.connected = true
    }
  }

  Component.onCompleted: socketPathProc.running = true

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "\uf111"
    active: true
    activeColor: root.stateColor
    tooltipText: root.tooltipLabel
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        root.toggleDesktopWidget()
      } else {
        root.popupOpen = !root.popupOpen
      }
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(300))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(8)

      Text {
        textFormat: Text.PlainText
        text: strings.t("panel.title")
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.subtitle
        font.bold: true
      }

      Row {
        spacing: Style.space(8)

        Rectangle {
          width: Style.space(10)
          height: Style.space(10)
          radius: width / 2
          color: root.stateColor
          anchors.verticalCenter: parent.verticalCenter
        }

        Text {
          textFormat: Text.PlainText
          text: root.stateLabel
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }
      }

      Text {
        textFormat: Text.PlainText
        text: root.statusMessage.length > 0 ? root.statusMessage : strings.t("panel.noMessage")
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
        wrapMode: Text.Wrap
        width: parent.width
        opacity: 0.9
      }

      Text {
        textFormat: Text.PlainText
        text: strings.tn("panel.sessions", root.sessionsTotal).arg(Commons.I18n.formatNumber(root.sessionsTotal))
          + "  ·  " + strings.tn("panel.working", root.sessionsWorking).arg(Commons.I18n.formatNumber(root.sessionsWorking))
          + "  ·  " + strings.tn("panel.waitingCount", root.sessionsWaiting).arg(Commons.I18n.formatNumber(root.sessionsWaiting))
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
        wrapMode: Text.Wrap
        width: parent.width
        opacity: 0.8
      }

      Text {
        textFormat: Text.PlainText
        text: strings.tn("panel.pending", root.pendingPermissions + root.pendingForms).arg(Commons.I18n.formatNumber(root.pendingPermissions + root.pendingForms))
          + (root.appVersion.length > 0 ? "  ·  OpenCode " + root.appVersion : "")
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
        wrapMode: Text.Wrap
        width: parent.width
        opacity: 0.8
      }

      Rectangle {
        width: parent.width
        height: Style.space(30)
        radius: Style.space(6)
        color: toggleArea.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.05)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.08)

        Text {
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: strings.t("panel.toggleWidget")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }

        MouseArea {
          id: toggleArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            root.toggleDesktopWidget()
            root.close()
          }
        }
      }
    }
  }
}
