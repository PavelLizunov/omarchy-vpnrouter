import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import "lib/Protocol.js" as Protocol
import "lib/Model.js" as Model
import "lib/I18n.js" as I18n

Item {
  id: root

  property var settings: ({})
  property var shell: null
  property var pendingNavigation: null

  // A singleton target avoids per-monitor IPC ownership races. The host still
  // chooses the focused bar instance; only navigation travels through the service.
  IpcHandler {
    enabled: !root.processDisabled
    target: "io.github.pavellizunov.vpnrouter.ui"
    function open(payloadJson: string): string { return root.requestNavigation(payloadJson) ? "ok" : "invalid" }
  }

  function requestNavigation(payloadJson) {
    if (typeof payloadJson !== "string" || payloadJson.length > 1024) return false
    var request
    try { request = JSON.parse(payloadJson) } catch (e) { return false }
    if (!request || typeof request !== "object" || Array.isArray(request)) return false
    var pages = ["home", "servers", "subscriptions", "apps", "rules", "settings", "diagnostics", "free", "profiles", "custom"]
    if (pages.indexOf(request.page) === -1) return false
    if (request.form !== undefined && !(request.page === "servers" && request.form === "import") &&
        !(request.page === "subscriptions" && request.form === "add")) return false
    if (request.locale !== undefined && ["auto", "en", "ru"].indexOf(request.locale) === -1) return false
    if (!root.shell || typeof root.shell.summon !== "function") return false
    root.pendingNavigation = { page: request.page, form: request.form || "" }
    if (root.shell.summon("io.github.pavellizunov.vpnrouter", "{}") !== true) {
      root.pendingNavigation = null
      return false
    }
    if (request.locale !== undefined) root.setLocale(request.locale)
    return true
  }

  // ---- Service Lifecycle and Binary Resolution ------------------------------
  readonly property string helperPath: {
    var raw = Qt.resolvedUrl("bin/vpnrouter-headless").toString()
    return raw.replace("file://", "")
  }

  property bool helperPresent: false
  property bool backendMissing: false
  property string unavailableReason: ""
  property var unavailableReasonCode: null
  property bool serversLoaded: false
  property bool subscriptionsLoaded: false
  property bool snapshotLoaded: false
  property bool starting: false
  property int startDeadlineMs: 5000
  property bool _startFailureReported: false
  property var lastExitCode: null
  property bool controllerBusy: false
  property int retryCount: 0
  property int retryBackoffMs: 2000

  // ---- Protocol and Queue ----------------------------------------------------
  property var _pendingCallbacks: ({}) // id -> { onDone, onError, method, isUrgent, deadline }
  property int _pendingUrgentCount: 0
  readonly property int maxUrgentPending: 4
  property int requestDeadlineMs: 15000
  property var _requestQueue: Protocol.createRequestQueue(8)
  property var _accumulator: null
  // Process.write has no bytesToWrite API. A terminal response proves its whole
  // request left the pipe; deadlines do not. Keep that byte credit until ACK/exit.
  readonly property int maxWriteBacklogBytes: 5 * Protocol.MAX_FRAME_BYTES
  property var _unansweredWrites: ({})
  property int _writeBacklogBytes: 0
  property bool transportStalled: false

  // ---- Reactive State Model --------------------------------------------------
  property string state: "unavailable"
  property string revision: ""
  property string backendVersion: ""
  property string activeServer: ""
  property var telemetry: null
  property string routingMode: "split"
  property string routingAppsMode: "include"
  property string configMode: "generated"
  property bool busy: false
  property string errorCode: ""
  property string lastError: ""
  property string lastErrorKey: ""
  property var lastErrorArgs: []
  property string lastErrorMethod: ""
  readonly property string lastErrorText: lastErrorKey ? root.tr(lastErrorKey, lastErrorArgs) : lastError
  onLastErrorChanged: { lastErrorKey = ""; lastErrorArgs = []; lastErrorMethod = "" }

  function setLastError(key, args, message, method) {
    root.lastError = key ? root.tr(key, args) : message || ""
    root.lastErrorKey = key || ""
    root.lastErrorArgs = args || []
    root.lastErrorMethod = method || ""
  }

  function clearLastError() {
    root.setLastError("", [], "", "")
  }

  function errorTranslationKey(code) {
    return ({ busy: "error.busy", conflict: "error.conflict", cancelled: "error.cancelled",
      timeout: "error.timeout", unavailable: "backend.connectUnavailable", not_removable: "error.notRemovable",
      not_found: "error.notFound", storage_error: "error.storage", internal_error: "error.generic",
      invalid_request: "error.protocol", invalid_argument: "form.failed", stop_failed: "error.stopFailed",
      subscription_refresh_failed: "subscriptions.refreshFailed", no_verified_server: "servers.noVerifiedServer",
      connect_failed: "error.connectFailed", apply_failed: "error.applyFailed",
      connection_lost: "error.connectionLost", vpn_conflict: "error.vpnConflict",
      depth_limit_exceeded: "error.depthLimit", duplicate_key: "error.duplicateKey", invalid_id: "error.invalidId",
      invalid_version: "error.invalidVersion", payload_too_large: "error.payloadTooLarge",
      unknown_method: "error.unknownMethod", unsupported: "error.unsupported", controller_busy: "backend.controllerBusy" })[code] || ""
  }
  // Safe default: connect is false until handshake/snapshot explicitly confirms it
  property bool superStrictMode: false
  property string superStrictState: "off"
  property var capabilities: ({ connect: false, killSwitch: false, dnsLockdown: false, superStrict: false, serverAutoSelect: false, serverAutoConnect: false })

  // Active in-flight operation description (for pending/busy indicator)
  property string activeOperation: ""
  // A periodic status read must not disable the focused control. Once an
  // action queues behind it, lock the form before a second click can enqueue
  // another full-list replacement against the same revision.
  property bool _queueWaiting: false
  readonly property bool foregroundPending: !!activeOperation &&
    (activeOperation !== "snapshot" || !snapshotLoaded || _queueWaiting)
  // A click can arrive while the panel is still loading. Keep cancellation
  // attached to the requested action, never to the read in front of it.
  property var queuedConnection: null
  property string activeRequestId: ""
  property var activeProgress: null // { id, stage, completed, total }

  // Testing & Harness Controls
  property bool processDisabled: false
  property var fakeBackend: null

  // I18n Reactivity State
  property int i18nRevision: 0
  property string locale: "auto"
  property string effectiveLocale: I18n.getEffectiveLocale()

  // Collections
  property var servers: []
  property int serversTotal: 0
  property var subscriptions: []
  property int subscriptionsTotal: 0
  property var serverVerification: null
  property var serverTest: null
  property var freeVerification: null
  property var freeTest: null
  property var freeServers: []
  property int freeTotal: 0
  property bool appsLoaded: false
  property bool appsLoadFailed: false
  property string appsRevision: ""
  property var appsRead: null
  // Only the current write and its matching readback can retain the old
  // rows on screen. appsLoaded remains the authority for editing them.
  readonly property bool confirmingApps: {
    if (!snapshotLoaded || appsLoadFailed) return false
    if (activeOperation === "apps.set") {
      var request = root._requestQueue.getActive()
      return !!request && request.params.mode === routingAppsMode
    }
    return !!appsRead && appsRead.readbackMode === routingAppsMode && appsRead.revision === revision
  }
  property var apps: ({ include: [], exclude: [], running: [] })
  property var profiles: []
  property var rules: ({ text: "", priority: "toggles_first" })
  property var rulesRead: null
  property string rulesRevision: ""
  property var customConfigs: []
  property string customRevision: ""
  property var settingsData: null
  property var settingsRead: null
  property bool settingsSaving: false
  property var diagnosticsItems: []
  property string diagnosticsExportPath: ""

  // Convenience computed properties
  readonly property bool isConnected: state === "connected"
  readonly property bool isConnecting: state === "connecting"
  readonly property bool isDisconnecting: state === "disconnecting"
  // The service can announce a final state just before the matching
  // disconnect/cancel reply arrives. Do not advertise a click we would drop.
  readonly property bool controlPending: root._pendingUrgentCount > 0
  readonly property bool isError: state === "error" || errorCode !== ""
  readonly property bool isUnavailable: state === "unavailable"
  readonly property bool unconfirmedTunnel: state === "error" && capabilities.disconnect === true
  readonly property bool autoConnecting: activeOperation === "servers.autoConnect" || (!!queuedConnection && queuedConnection.method === "servers.autoConnect")
  readonly property bool selectingServer: activeOperation === "servers.autoSelect" || (!!queuedConnection && queuedConnection.method === "servers.autoSelect") || autoConnecting

  // A background engine replacement can outlive the panel or its last event.
  // Ask the daemon even when a previously active session is being rechecked.
  Timer {
    objectName: "vpnSessionRecheck"
    interval: root.unconfirmedTunnel || root.isConnecting || root.isDisconnecting ? 2500 : 12000
    repeat: true
    running: !root.processDisabled && root.snapshotLoaded && !root.transportStalled &&
      (root.isConnected || root.unconfirmedTunnel || root.isConnecting || root.isDisconnecting || root.errorCode === "connection_lost")
    onTriggered: if (!root.activeRequestId && !root._pendingUrgentCount) root.refreshSnapshot()
  }

  signal backendReady()
  signal stateChangedNotice(string newState)
  signal progressNotice(var progressObj)
  signal errorNotice(string code, string message)

  // UI entry points can have distinct JS import contexts in the live host.
  // Translate through this service, which owns the loaded catalogs.
  function tr(key, args) {
    var _ = root.i18nRevision
    return I18n.t(key, args)
  }

  // Omarchy 4.0.4 has no Commons.I18n singleton.
  readonly property var hostI18n: typeof Commons.I18n !== "undefined" ? Commons.I18n : null

  function systemLanguage() {
    return root.hostI18n && typeof root.hostI18n.language === "string"
      ? root.hostI18n.language : Quickshell.env("LANG")
  }

  Connections {
    target: root.hostI18n
    ignoreUnknownSignals: true
    function onLanguageChanged() { root.setLocale(root.locale) }
  }

  function setLocale(loc) {
    var userLang = root.systemLanguage()
    I18n.setLocale(loc, userLang)
    root.locale = loc
    root.effectiveLocale = I18n.getEffectiveLocale()
    root.i18nRevision++
    if (root.settings) {
      root.settings.locale = loc
    }
  }

  onSettingsChanged: {
    var userLang = root.systemLanguage()
    var configuredLocale = settings && settings.locale ? settings.locale : "auto"
    I18n.setLocale(configuredLocale, userLang)
    root.locale = configuredLocale
    root.effectiveLocale = I18n.getEffectiveLocale()
    root.i18nRevision++
  }

  // ---- Locale loader --------------------------------------------------------
  FileView {
    id: enFile
    path: Qt.resolvedUrl("locales/en.json").toString().replace("file://", "")
    printErrors: true
    blockLoading: true
    onLoadFailed: function(error) { console.warn("VPNRouter catalog load failed", path, error) }
    onLoaded: {
      try {
        var obj = JSON.parse(text())
        I18n.setCatalogs(obj, null)
        root.i18nRevision++
      } catch (e) { console.warn("VPNRouter invalid catalog", path, String(e)) }
    }
  }

  FileView {
    id: ruFile
    path: Qt.resolvedUrl("locales/ru.json").toString().replace("file://", "")
    printErrors: true
    blockLoading: true
    onLoadFailed: function(error) { console.warn("VPNRouter catalog load failed", path, error) }
    onLoaded: {
      try {
        var obj = JSON.parse(text())
        I18n.setCatalogs(null, obj)
        root.i18nRevision++
      } catch (e) { console.warn("VPNRouter invalid catalog", path, String(e)) }
    }
  }

  property var _i18nListener: function(r) {
    root.i18nRevision = r
    root.effectiveLocale = I18n.getEffectiveLocale()
  }

  Component.onCompleted: {
    var userLang = root.systemLanguage()
    var configuredLocale = settings && settings.locale ? settings.locale : "auto"
    I18n.setLocale(configuredLocale, userLang)
    root.locale = configuredLocale
    root.effectiveLocale = I18n.getEffectiveLocale()
    I18n.addListener(_i18nListener)
    initAccumulator()
    checkBundledBackend()
    checkHelperAndStart()
  }

  Component.onDestruction: {
    I18n.removeListener(_i18nListener)
    tearDown()
  }

  function initAccumulator() {
    _accumulator = Protocol.createChunkAccumulator(
      function(frame) {
        handleIncomingFrame(frame)
      },
      function(err) {
        root.setLastError("error.protocol")
        errorNotice(err.code || "protocol_error", lastError)
        if (err.code === "buffer_overflow") {
          root.flushAllQueued("transport_error", I18n.t("error.protocol"))
        }
      }
    )
  }

  function flushAllQueued(code, message) {
    root.queuedConnection = null
    var flushed = _requestQueue.clearAll()
    for (var i = 0; i < flushed.length; i++) {
      var it = flushed[i]
      if (it && typeof it.onError === "function") {
        it.onError({ code: code || "transport_error", message: message || I18n.t("error.transport") })
      }
    }
  }

  function flushQueuedMutations(reasonMsg) {
    root.queuedConnection = null
    var flushed = _requestQueue.flushQueued(function(item) {
      if (!item) return false
      if (item.needsRevision === true) return true
      var m = item.method || ""
      return m.indexOf(".set") !== -1 || m.indexOf(".select") !== -1 ||
             m.indexOf(".import") !== -1 || m.indexOf(".remove") !== -1 ||
             m.indexOf(".add") !== -1 || m.indexOf(".apply") !== -1
    })
    for (var i = 0; i < flushed.length; i++) {
      var it = flushed[i]
      if (it && typeof it.onError === "function") {
        it.onError({ code: "cancelled", message: reasonMsg || I18n.t("error.cancelled") })
      }
    }
  }

  function checkDeadlines(currentTime) {
    var now = currentTime || Date.now()
    var timedOutIds = []
    for (var id in root._pendingCallbacks) {
      var cb = root._pendingCallbacks[id]
      if (cb && cb.deadline && now > cb.deadline) {
        timedOutIds.push(id)
      }
    }

    if (timedOutIds.length) root.pauseTransport()
    for (var i = 0; i < timedOutIds.length; i++) {
      var tid = timedOutIds[i]
      var timedOutCb = root._pendingCallbacks[tid]
      if (!timedOutCb) continue
      delete root._pendingCallbacks[tid]

      if (timedOutCb.isUrgent && root._pendingUrgentCount > 0) {
        root._pendingUrgentCount--
      }

      var activeItem = root._requestQueue.getActive()
      var isOrdinary = (activeItem && activeItem.id === tid) || (root.activeRequestId === tid && !timedOutCb.isUrgent)

      if (isOrdinary) {
        root.activeRequestId = ""
        root.activeOperation = ""
        root.activeProgress = null
        root._requestQueue.clearActive()
      }

      var errObj = { code: "timeout", message: I18n.t("error.timeout") }
      root.setLastError("error.transportStalled", [], "", timedOutCb.method)
      root.errorNotice("timeout", errObj.message)
      if (timedOutCb.onError && typeof timedOutCb.onError === "function") {
        timedOutCb.onError(errObj)
      }

      if (isOrdinary) {
        root.pumpQueue()
      }
    }
  }

  Timer {
    id: deadlineWatchdog
    objectName: "vpnDeadlineWatchdog"
    interval: 1000
    repeat: true
    running: root.activeRequestId !== "" || root._pendingUrgentCount > 0
    onTriggered: root.checkDeadlines()
  }

  function feedChunk(chunk) {
    if (_accumulator) _accumulator.feed(chunk)
  }

  function feedFrame(frame) {
    handleIncomingFrame(frame)
  }

  property bool _shuttingDown: false

  function checkHelperAndStart() {
    if (processDisabled) return
    if (backendProc.running) return
    root._shuttingDown = false
    root._startFailureReported = false
    root.clearLastError()
    root.starting = true
    backendProc.running = true
  }

  function tearDown() {
    root._shuttingDown = true
    retryTimer.stop()
    if (backendProc.running) {
      backendProc.signal(15) // SIGTERM
    }
  }

  // ---- Process Wiring -------------------------------------------------------
  Process {
    id: backendProc
    command: [root.helperPath, "--auto"]
    stdinEnabled: true

    stdout: SplitParser {
      splitMarker: "" // Raw unbuffered chunks; bounded by root._accumulator
      onRead: function(chunk) {
        if (root._accumulator) {
          root._accumulator.feed(chunk)
        }
      }
    }

    onRunningChanged: if (root && root.starting && !running) root.backendStartFailed("backend.startFailed")
    onStarted: if (root) root.backendStarted()
    onExited: function(exitCode) { root.backendExited(exitCode) }
  }

  Timer {
    id: startDeadline
    interval: root.startDeadlineMs
    running: root.starting
    onTriggered: {
      root.backendStartFailed("backend.startTimeout")
      // Only an attempt which never emitted started is stopped by this deadline.
      backendProc.running = false
    }
  }

  function backendStartFailed(messageKey) {
    if (!root.starting) return
    root._startFailureReported = true
    root.backendExited(-1, messageKey)
  }

  function backendStarted() {
    if (root._startFailureReported || root._shuttingDown) {
      backendProc.running = false
      return
    }
    retryTimer.stop()
    root._unansweredWrites = ({})
    root._writeBacklogBytes = 0
    root.transportStalled = false
    root.helperPresent = true
    root.backendMissing = false
    root.snapshotLoaded = false
    root.appsLoaded = false
    root.appsRead = null
    root.appsLoadFailed = false
    root.appsRevision = ""
    root.settingsData = null
    root.settingsRead = null
    root.settingsSaving = false
    root.rulesRead = null
    root.rulesRevision = ""
    root.customRevision = ""
    root.starting = false
    // Starting a wrapper is not a successful handshake.
    Qt.callLater(function() {
      if (backendProc.running) root.refreshSnapshot(function() { root.backendReady() })
    })
  }

  function backendExited(exitCode, startFailureKey) {
    // A timed-out start may subsequently emit exited. Finalize it just once.
    if (root._startFailureReported && !startFailureKey) return
    root.starting = false
    root._unansweredWrites = ({})
    root._writeBacklogBytes = 0
    root.transportStalled = false
    root.helperPresent = false
    root.backendMissing = exitCode === 127
    root.state = "unavailable"
    root.telemetry = null
    root.superStrictState = "unverified"
    root.capabilities = ({ connect: false, killSwitch: false, dnsLockdown: false, superStrict: false, serverAutoSelect: false, serverAutoConnect: false })
    root.unavailableReason = ""
    root.unavailableReasonCode = null
    root.serversLoaded = false
    root.subscriptionsLoaded = false
    root.snapshotLoaded = false
    root.appsLoaded = false
    root.appsRead = null
    root.appsLoadFailed = false
    root.appsRevision = ""
    root.settingsData = null
    root.settingsRead = null
    root.settingsSaving = false
    root.rulesRead = null
    root.rulesRevision = ""
    root.customRevision = ""
    root.busy = false
    root.activeOperation = ""
    root.activeRequestId = ""
    root.activeProgress = null
    if (root._accumulator) root._accumulator.reset()

    root.lastExitCode = exitCode
    var message = I18n.t("backend.retrying")
    for (var id in root._pendingCallbacks) {
      var cb = root._pendingCallbacks[id]
      if (cb && typeof cb.onError === "function") {
        cb.onError({ code: "process_exited", message: message })
      }
    }
    root._pendingCallbacks = ({})
    root._pendingUrgentCount = 0
    root.flushAllQueued("process_exited", message)

    if (root._shuttingDown) return
    if (exitCode !== 0) root.controllerBusy = false
    if (root.backendMissing) {
      root.clearLastError()
      retryTimer.stop()
      checkBundledBackend()
      return
    }
    if (!root.controllerBusy) root.setLastError(startFailureKey || "backend.retrying", [], "", "snapshot")
    root.retryBackoffMs = Math.min(30000, Math.round(root.retryBackoffMs * (root.retryCount > 0 ? 1.5 : 1)))
    root.retryCount++
    retryTimer.interval = root.retryBackoffMs
    retryTimer.restart()
  }

  Timer {
    id: retryTimer
    repeat: false
    onTriggered: {
      // Wait for a timed-out attempt to exit before creating another process.
      if (backendProc.running && !root.helperPresent) retryTimer.restart()
      else root.checkHelperAndStart()
    }
  }

  // ---- Bundled backend package ----------------------------------------------
  // backend/ ships the vpnrouter-headless Arch package; installing it runs only
  // on an explicit click and asks for the password through the shell's polkit agent.
  readonly property string backendToolPath: Qt.resolvedUrl("bin/vpnrouter-backend").toString().replace("file://", "")
  property string backendInstallState: "unknown" // unknown|unbundled|missing|outdated|approval_required|current|installing
  property string bundledBackendVersion: ""
  property string installedBackendVersion: ""
  property string backendInstallError: ""
  readonly property bool canInstallBackend: backendInstallState === "missing" || backendInstallState === "outdated"

  Process {
    id: backendCheckProc
    command: [root.backendToolPath, "check"]
    stdout: StdioCollector { onStreamFinished: root.applyBundledBackendCheck(text) }
  }

  Process {
    id: backendInstallProc
    command: [root.backendToolPath, "install"]
    onStarted: installStartDeadline.stop()
    onExited: function(exitCode) {
      if (root && root.backendInstallState === "installing") root.bundledBackendInstalled(exitCode)
    }
  }

  Timer {
    id: installStartDeadline
    interval: root.startDeadlineMs
    onTriggered: {
      if (root.backendInstallState !== "installing") return
      backendInstallProc.running = false
      if (root.backendInstallState === "installing") root.bundledBackendInstalled(1)
    }
  }

  function checkBundledBackend() {
    if (root.processDisabled || backendCheckProc.running || backendInstallProc.running ||
        root.backendInstallState === "installing") return
    backendCheckProc.running = true
  }

  function applyBundledBackendCheck(text) {
    var result = null
    try { result = JSON.parse(String(text).trim()) } catch (e) { return }
    if (!result || ["unbundled", "approval_required", "missing", "outdated", "current"].indexOf(result.state) < 0) return
    root.bundledBackendVersion = result.bundled || ""
    root.installedBackendVersion = result.installed || ""
    if (root.backendInstallState !== "installing") root.backendInstallState = result.state
    if (result.state === "current") root.backendInstallError = ""
  }

  function installBundledBackend() {
    if (root.processDisabled || !root.canInstallBackend || backendInstallProc.running ||
        root.isConnected || root.isConnecting || root.isDisconnecting || root.unconfirmedTunnel ||
        root.queuedConnection || root.selectingServer || root.controlPending || root.busy) return
    root.backendInstallError = ""
    root.backendInstallState = "installing"
    // The running helper belongs to the old package. Let it stop its sing-box
    // before pacman replaces the files, or the tunnel outlives its owner.
    tearDown()
    installAfterStop.elapsedMs = 0
    installAfterStop.start()
  }

  Timer {
    id: installAfterStop
    property int elapsedMs: 0
    interval: 200
    repeat: true
    onTriggered: {
      elapsedMs += interval
      if (backendProc.running && elapsedMs < 25000) return
      stop()
      if (backendProc.running) {
        root.bundledBackendInstalled(1, root.tr("error.stopFailed"))
        return
      }
      installStartDeadline.restart()
      backendInstallProc.running = true
    }
  }

  function bundledBackendInstalled(exitCode, stopError) {
    installStartDeadline.stop()
    root.backendInstallState = "unknown"
    // 126: the password prompt was dismissed; leave the previous state silently.
    if (exitCode !== 0 && exitCode !== 126) {
      // Never render arbitrary installer output in the desktop shell.
      root.backendInstallError = stopError || root.tr(exitCode === 3 ? "backend.approvalRequired" : "backend.verifyInstall")
    }
    checkBundledBackend()
    root._shuttingDown = false
    root.retryCount = 0
    root.retryBackoffMs = 2000
    if (backendProc.running) retryTimer.restart()
    else checkHelperAndStart()
  }

  // ---- Protocol Frame Handling ----------------------------------------------
  function handleIncomingFrame(frame) {
    if (!frame) return

    if (frame.type === "event") {
      handleEvent(frame.event, frame.data)
      return
    }

    if (frame.type === "response") {
      if (frame.id === null && frame.isError) {
        var code = frame.error && frame.error.code || "protocol_error"
        root.controllerBusy = code === "controller_busy"
        root.setLastError(root.controllerBusy ? "backend.controllerBusy" : "error.protocol", [], "", "snapshot")
        root.errorNotice(code, root.lastError)
        return
      }
      handleResponse(frame.id, frame.isError, frame.result, frame.error)
      return
    }
  }

  function handleEvent(eventName, eventData) {
    if (eventName === "state") {
      applySnapshot(eventData)
      stateChangedNotice(root.state)
    } else if (eventName === "progress") {
      if (eventData) {
        root.activeProgress = {
          // Feature events carry a resource ID or no ID, not a request ID.
          id: String(eventData.id || ""),
          stage: String(eventData.stage || ""),
          completed: Number(eventData.completed) || 0,
          total: Number(eventData.total) || 1
        }
        progressNotice(root.activeProgress)
      }
    }
  }

  function handleResponse(reqId, isError, result, error) {
    var acknowledgedBytes = typeof root._unansweredWrites[reqId] === "number" ? root._unansweredWrites[reqId] : 0
    delete root._unansweredWrites[reqId]
    root._writeBacklogBytes -= acknowledgedBytes
    var cb = root._pendingCallbacks[reqId]
    // A deadline/exit already finalized this request. Ignore its late terminal frame.
    if (!cb) return
    var isUrgentCb = cb && cb.isUrgent === true
    if (cb) {
      delete root._pendingCallbacks[reqId]
      if (isUrgentCb && root._pendingUrgentCount > 0) {
        root._pendingUrgentCount--
      }
    }

    // Only clear active if this response matches ordinary in-flight operation
    var activeItem = root._requestQueue.getActive()
    var isOrdinaryActive = (activeItem && activeItem.id === reqId) || (root.activeRequestId === reqId && !isUrgentCb)

    if (isOrdinaryActive) {
      root.activeRequestId = ""
      root.activeOperation = ""
      root.activeProgress = null
      root._requestQueue.clearActive()
    }

    if (isError) {
      var errCode = error ? error.code : "unknown_error"
      var errMsg = error ? error.message : I18n.t("error.generic")
      var errorKey = root.errorTranslationKey(errCode)
      if (errorKey) errMsg = root.tr(errorKey)
      // Forms with an error callback own localized, operation-specific feedback.
      // Keep the hero for otherwise unhandled service failures.
      if (typeof cb.onError !== "function") root.setLastError(errorKey, [], errMsg, cb.method)
      if (errCode === "conflict") {
        root.flushQueuedMutations(I18n.t("error.conflict"))
        if (cb.method !== "snapshot") root.refreshSnapshot()
      }
      root.errorNotice(errCode, errMsg)
      if (cb && typeof cb.onError === "function") {
        cb.onError({ code: errCode, message: errMsg, messageKey: errorKey })
      }
      // Bounded output may drop the final state event; error frames carry no snapshot.
      if (errCode !== "conflict" && cb.method !== "snapshot" && (root.busy || cb.method === "connect" || cb.method === "disconnect" || cb.method === "servers.autoConnect"))
        root.refreshSnapshot()
    } else {
      // An unrelated read must not hide a failed mutation or verification.
      var needsTunnel = cb.method === "servers.test" && result && result.requiresTunnel === true
      if (root.lastErrorMethod === cb.method && (!result || (result.ok !== false && (result.reachable !== false || needsTunnel))))
        root.clearLastError()
      if (cb && typeof cb.onDone === "function") {
        cb.onDone(result)
      }
    }

    // Only pump queue if ordinary active operation completed
    if (isOrdinaryActive) {
      // Mutation results are captured while backend busy=true; their terminal
      // response means that this serialized operation has finished.
      if (!isError && cb.method !== "snapshot") root.busy = false
      root.pumpQueue()
    }
  }

  function applySnapshot(data) {
    var norm = Model.normalizeSnapshot(data)
    root.state = norm.state
    if (norm.revision !== root.revision) {
      root.settingsData = null
      root.appsLoaded = false
      root.appsRevision = ""
    }
    root.revision = norm.revision
    root.backendVersion = norm.backendVersion
    root.activeServer = norm.activeServer
    root.telemetry = norm.telemetry
    root.routingMode = norm.routingMode
    root.routingAppsMode = norm.routingAppsMode
    root.configMode = norm.configMode
    root.busy = norm.busy
    root.errorCode = norm.errorCode || ""
    root.capabilities = norm.capabilities
    root.superStrictMode = norm.superStrictMode
    root.superStrictState = norm.superStrictState
    root.unavailableReason = norm.unavailableReason
    root.unavailableReasonCode = norm.unavailableReasonCode || null
    root.snapshotLoaded = true
  }

  // ---- Dispatch and Queue ---------------------------------------------------
  function transportError(method, onError) {
    root.setLastError("error.transportStalled", [], "", method)
    var error = { code: "transport_stalled", message: root.lastErrorText, messageKey: "error.transportStalled" }
    root.errorNotice(error.code, error.message)
    if (onError) onError(error)
    return null
  }

  function pauseTransport() {
    if (root.transportStalled) return
    root.queuedConnection = null
    root.transportStalled = true
    // Do not terminate the helper: it may still own an active VPN.
    var queued = root._requestQueue.flushQueued()
    root.transportError("", null)
    for (var i = 0; i < queued.length; i++) {
      if (queued[i].onError) queued[i].onError({ code: "transport_stalled",
        message: root.tr("error.transportStalled"), messageKey: "error.transportStalled" })
    }
  }

  function reserveWrite(reqId, text) {
    var bytes = Protocol.getUtf8ByteLength(text)
    if (root.transportStalled || root._writeBacklogBytes + bytes > root.maxWriteBacklogBytes) {
      root.pauseTransport()
      return false
    }
    root._unansweredWrites[reqId] = bytes
    root._writeBacklogBytes += bytes
    return true
  }

  function sendRequest(method, params, onDone, onError, isUrgent, customTimeoutMs) {
    if (root.transportStalled) return root.transportError(method, onError)
    if (!backendProc.running && !root.fakeBackend) {
      if (!root.controllerBusy && (root.starting || retryTimer.running)) {
        var startupMessage = root.starting ? root.tr("backend.startingDetail") : root.lastErrorText
        if (onError) onError({ code: "not_running", message: startupMessage })
        return null
      }
      var unavailableCode = root.controllerBusy ? "controller_busy" : "not_running"
      root.setLastError(root.controllerBusy ? "backend.controllerBusy" : "backend.notRunning", [], "", method)
      root.errorNotice(unavailableCode, root.lastError)
      if (onError) onError({ code: unavailableCode, message: root.lastError })
      return null
    }
    var reqId = Protocol.generateRequestId("req")
    var hasRevision = false
    var originalParams = {}
    if (params && typeof params === "object") {
      for (var k in params) {
        if (k === "revision") {
          hasRevision = true
        } else {
          originalParams[k] = params[k]
        }
      }
    }

    // A queued mutation must not silently replace the result of an automatic
    // choice when the user switches tabs during server verification.
    if (hasRevision && (root.queuedConnection || root.activeOperation === "servers.autoSelect" || root.activeOperation === "servers.autoConnect")) {
      var busyError = { code: "busy", message: root.tr("error.busy"), messageKey: "error.busy" }
      if (onError) onError(busyError)
      else root.setLastError("error.busy", [], "", method)
      return null
    }

    // Match backend budgets: connect has 60 s launch + 20 s warmup + teardown;
    // disconnect may wait for the lifecycle gate and then stop the core.
    var timeoutDuration = customTimeoutMs || ({ connect: 100000, disconnect: 35000,
      "servers.select": 60000, "servers.autoSelect": 100000, "servers.autoConnect": 250000,
      "servers.verify": 20000, "free.verify": 20000 })[method] || root.requestDeadlineMs
    if (!customTimeoutMs && method === "subscriptions.refresh")
      timeoutDuration = Math.min(1800000, Math.max(30000, (originalParams.id ? 1 : root.subscriptionsTotal || 1) * 20000))

    if (isUrgent) {
      // Bound urgent callback count
      if (root._pendingUrgentCount >= root.maxUrgentPending) {
        var queueFullErr = { code: "queue_full", message: I18n.t("error.queueFull") }
        root.setLastError("error.queueFull", [], "", method)
        root.errorNotice("queue_full", root.lastError)
        if (onError) onError(queueFullErr)
        return null
      }

      var urgentFormatted = Protocol.formatRequest(method, originalParams, reqId)
      if (!urgentFormatted.ok) {
        if (onError) onError({ code: "format_error", message: I18n.t("error.format") })
        return null
      }

      if (!root.reserveWrite(reqId, urgentFormatted.text)) return root.transportError(method, onError)
      root._pendingUrgentCount++
      root._pendingCallbacks[reqId] = {
        onDone: onDone,
        onError: onError,
        method: method,
        isUrgent: true,
        deadline: Date.now() + timeoutDuration
      }

      if (fakeBackend) {
        if (typeof fakeBackend.write === "function") fakeBackend.write(urgentFormatted.text)
        else if (typeof fakeBackend === "function") fakeBackend(urgentFormatted.text)
        return reqId
      } else if (backendProc.running) {
        backendProc.write(urgentFormatted.text)
        return reqId
      } else {
        root._pendingUrgentCount--
        delete root._pendingCallbacks[reqId]
        root._writeBacklogBytes -= root._unansweredWrites[reqId] || 0
        delete root._unansweredWrites[reqId]
        if (onError) onError({ code: "not_running", message: I18n.t("backend.notRunning") })
        return null
      }
    }

    var item = {
      id: reqId,
      method: method,
      params: originalParams,
      needsRevision: hasRevision,
      expectedRevision: hasRevision && ["settings.set", "rules.set", "rules.import", "servers.remove",
        "subscriptions.remove", "custom.remove", "custom.import", "free.apply", "apps.set"].indexOf(method) >= 0 ? params.revision : null,
      onDone: onDone,
      onError: onError,
      isUrgent: false,
      timeoutMs: timeoutDuration
    }

    var qRes = root._requestQueue.enqueue(item)
    if (!qRes.ok) {
      root.setLastError("error.queueFull", [], "", method)
      root.errorNotice(qRes.error, root.lastError)
      if (onError) onError({ code: qRes.error, message: I18n.t("error.queueFull") })
      return null
    }

    if (method === "connect" || method === "servers.autoConnect" || method === "servers.autoSelect")
      root.queuedConnection = { id: item.id, method: method }
    root.pumpQueue()
    return item.id
  }

  function pumpQueue() {
    if (root.transportStalled) return
    if (!backendProc.running && !fakeBackend) return
    var next = root._requestQueue.dequeueNext()
    root._queueWaiting = root._requestQueue.size() > 0
    if (!next) return
    // Confirmations and drafts are specific to the snapshot the user reviewed.
    if ((next.method === "settings.set" && !root.settingsData) ||
        (next.expectedRevision != null && next.expectedRevision !== root.revision)) {
      root._requestQueue.clearActive()
      if (next.onError) next.onError({ code: "conflict" })
      else root.setLastError("error.conflict", [], "", next.method)
      root.pumpQueue()
      return
    }

    root.activeRequestId = next.id
    root.activeOperation = next.method
    if (root.queuedConnection && root.queuedConnection.id === next.id) root.queuedConnection = null

    var dispatchParams = {}
    if (next.params) {
      for (var k in next.params) {
        dispatchParams[k] = next.params[k]
      }
    }
    if (next.needsRevision) {
      dispatchParams.revision = root.revision
    }

    var reqResult = Protocol.formatRequest(next.method, dispatchParams, next.id)
    if (!reqResult.ok) {
      root.activeRequestId = ""
      root.activeOperation = ""
      root._requestQueue.clearActive()
      if (next.onError) next.onError({ code: "format_error", message: I18n.t("error.format") })
      root.pumpQueue()
      return
    }

    if (!root.reserveWrite(next.id, reqResult.text)) {
      root.activeRequestId = ""
      root.activeOperation = ""
      root._requestQueue.clearActive()
      root.transportError(next.method, next.onError)
      return
    }

    root._pendingCallbacks[next.id] = {
      onDone: next.onDone,
      onError: next.onError,
      method: next.method,
      isUrgent: false,
      deadline: Date.now() + (next.timeoutMs || root.requestDeadlineMs)
    }

    if (fakeBackend) {
      if (typeof fakeBackend.write === "function") fakeBackend.write(reqResult.text)
      else if (typeof fakeBackend === "function") fakeBackend(reqResult.text)
    } else {
      backendProc.write(reqResult.text)
    }
  }

  // ---- Public API Actions ---------------------------------------------------

  function refreshSnapshot(onDone, onError) {
    // First startup may reclaim a legacy helper (20 s) and its engine (6 s).
    return sendRequest("snapshot", {}, function(res) {
      if (!res || typeof res.state !== "string" || typeof res.revision !== "string" ||
          !res.capabilities || typeof res.capabilities.connect !== "boolean") {
        root.setLastError("error.protocol", [], "", "snapshot")
        if (onError) onError({ code: "invalid_snapshot", message: root.lastError })
        return
      }
      if (root.controllerBusy) root.clearLastError()
      root.controllerBusy = false
      applySnapshot(res)
      root.retryCount = 0
      root.retryBackoffMs = 2000
      if (onDone) onDone(res)
    }, onError, false, root.snapshotLoaded ? root.requestDeadlineMs : 35000)
  }

  function connect(onDone, onError) {
    if (root.connectionPending() || root.unconfirmedTunnel || root.state === "connected" || root.state === "connecting" || root.state === "disconnecting") return null
    if (!root.capabilities || !root.capabilities.connect) {
      var msg = Model.unavailableText(root, ({ t: root.tr }))
      root.setLastError("", [], msg, "connect")
      root.errorNotice("capability_unavailable", msg)
      if (onError) onError({ code: "capability_unavailable", message: msg })
      return null
    }
    // Quick bar actions use this same admission check as the connection card.
    if (root.configMode === "custom" ? !root.activeServer : root.serversLoaded && !root.servers.length) {
      var missingKey = root.configMode === "custom" ? "simple.noActiveServer" : "servers.empty"
      root.setLastError(missingKey, [], "", "connect")
      root.errorNotice("invalid_argument", root.lastError)
      if (onError) onError({ code: "invalid_argument", message: root.lastError, messageKey: missingKey })
      return null
    }
    return sendRequest("connect", { revision: root.revision }, function(res) {
      root.clearSelectionError()
      applySnapshot(res)
      if (onDone) onDone(res)
    }, onError)
  }

  function disconnect(onDone, onError) {
    for (var pendingId in root._pendingCallbacks)
      if (root._pendingCallbacks[pendingId].method === "disconnect") return null
    // Flush unsafe queued mutations on disconnect
    root.flushQueuedMutations(I18n.t("error.cancelled"))
    return sendRequest("disconnect", {}, function(res) {
      root.clearSelectionError()
      applySnapshot(res)
      if (onDone) onDone(res)
    }, onError, true)
  }

  function cancel(targetId) {
    if (root.queuedConnection && (!targetId || targetId === root.queuedConnection.id)) {
      var item = root._requestQueue.cancel(root.queuedConnection.id)
      root.queuedConnection = null
      if (item && item.onError) item.onError({ code: "cancelled", message: root.tr("error.cancelled") })
      return null
    }
    if (!targetId && root.activeOperation === "servers.autoConnect") targetId = root.activeRequestId
    // A reattached controller has no callback ID for the service-owned connect.
    // Urgent disconnect cancels that global operation and tears down its engine.
    if (!targetId && (root.isConnecting || root.isDisconnecting)) return root.disconnect()
    var idToCancel = targetId || root.activeRequestId
    if (!idToCancel) return null
    return sendRequest("cancel", { id: idToCancel }, function(res) {
      // The target stays pending until its terminal response arrives.
      if (res && res.cancelled === true) root.activeProgress = null
    }, null, true)
  }

  // Servers
  function validPage(res) {
    return !!res && Array.isArray(res.items) && res.items.length <= 100 &&
      typeof res.total === "number" && isFinite(res.total) && res.total >= 0 && Math.floor(res.total) === res.total &&
      res.items.every(function(item) { return !!item && typeof item.id === "string" && (item.name === null || item.name === undefined || typeof item.name === "string") })
  }

  function listServers(offset, limit, onDone, onError) {
    return sendRequest("servers.list", { offset: offset || 0, limit: limit || 100 }, function(res) {
      if (!root.validPage(res)) {
        root.setLastError("error.protocol", [], "", "servers.list")
        if (onError) onError({ code: "invalid_response", message: root.lastError })
        return
      }
      root.servers = offset > 0 ? root.servers.slice(0, offset).concat(res.items) : res.items
      root.serversLoaded = true
      root.serversTotal = res.total
      if (!offset) { root.serverVerification = null; root.serverTest = null }
      if (onDone) onDone(root.servers)
    }, onError)
  }

  function selectServer(id, onDone, onError) {
    return sendRequest("servers.select", { revision: root.revision, id: id }, function(res) {
      root.clearSelectionError()
      applySnapshot(res)
      listServers()
      if (onDone) onDone(res)
    }, onError)
  }

  function connectionPending() {
    return root._pendingUrgentCount > 0 || !!root.queuedConnection ||
      ["connect", "servers.autoSelect", "servers.autoConnect"].indexOf(root.activeOperation) >= 0
  }

  function clearSelectionError() {
    if (root.lastErrorMethod === "servers.autoConnect" || root.lastErrorMethod === "servers.autoSelect") root.clearLastError()
  }

  function autoConnect(onDone, onError) {
    if (!root.capabilities || root.capabilities.serverAutoConnect !== true || root.superStrictMode ||
        root.configMode === "custom" || root.unconfirmedTunnel || root.connectionPending() ||
        ["disconnected", "connected", "error"].indexOf(root.state) < 0 ||
        (root.state !== "connected" && !root.capabilities.connect)) return null
    root.clearSelectionError()
    if (root.lastErrorMethod === "connect") root.clearLastError()
    // Verification, selection and launch share one daemon request and one ID.
    return sendRequest("servers.autoConnect", { revision: root.revision }, function(res) {
      if (!res || res.state !== "connected" || res.errorCode || typeof res.revision !== "string" ||
          !res.revision || typeof res.activeServer !== "string" || !res.activeServer ||
          !res.capabilities || typeof res.capabilities.connect !== "boolean") {
        root.setLastError("error.protocol", [], "", "servers.autoConnect")
        root.refreshSnapshot()
        if (onError) onError({ code: "invalid_snapshot", message: root.lastError })
        return
      }
      applySnapshot(res)
      listServers()
      if (onDone) onDone(res)
    }, onError)
  }

  function autoSelectServer(onDone, onError) {
    if (!root.capabilities || root.capabilities.serverAutoSelect !== true || root.connectionPending() ||
        root.unconfirmedTunnel || root.superStrictMode) return null
    return sendRequest("servers.autoSelect", { revision: root.revision }, function(res) {
      if (!res || typeof res.state !== "string" || typeof res.revision !== "string" ||
          typeof res.activeServer !== "string") {
        root.setLastError("error.protocol", [], "", "servers.autoSelect")
        if (onError) onError({ code: "invalid_snapshot", message: root.lastError })
        return
      }
      root.clearSelectionError()
      applySnapshot(res)
      listServers()
      if (onDone) onDone(res)
    }, onError)
  }

  function importServers(text, onDone, onError) {
    return sendRequest("servers.import", { revision: root.revision, text: text }, function(res) {
      applySnapshot(res)
      listServers()
      if (onDone) onDone(res)
    }, onError)
  }

  function removeServer(id, onDone, onError) {
    return sendRequest("servers.remove", { revision: root.revision, id: id }, function(res) {
      applySnapshot(res)
      listServers()
      if (onDone) onDone(res)
    }, onError)
  }

  function testServer(id, onDone, onError) {
    root.serverTest = null
    return sendRequest("servers.test", { id: id }, function(res) {
      root.serverTest = res
      if (res && res.id) {
        var copy = root.servers.slice()
        for (var i = 0; i < copy.length; i++) {
          if (copy[i].id === res.id) {
            copy[i].latencyMs = res.latencyMs
            break
          }
        }
        root.servers = copy
      }
      if (onDone) onDone(res)
    }, function(err) {
      root.servers = root.servers.map(function(item) { return item.id === id ? Object.assign({}, item, { latencyMs: null }) : item })
      root.serverTest = { id: id, errorCode: err.code || "unknown_error" }
      if (onError) onError(err)
    })
  }

  function verifyServer(id, onDone, onError) {
    root.serverVerification = null
    return sendRequest("servers.verify", { id: id }, function(res) {
      root.serverVerification = res
      if (onDone) onDone(res)
    }, function(err) {
      root.serverVerification = { id: id, ok: false, error: err.message, errorKey: err.messageKey || root.errorTranslationKey(err.code) }
      if (onError) onError(err)
    })
  }

  // Subscriptions
  function listSubscriptions(offset, limit, onDone, onError) {
    return sendRequest("subscriptions.list", { offset: offset || 0, limit: limit || 100 }, function(res) {
      if (!root.validPage(res)) {
        root.setLastError("error.protocol", [], "", "subscriptions.list")
        if (onError) onError({ code: "invalid_response", message: root.lastError })
        return
      }
      root.subscriptions = offset > 0 ? root.subscriptions.slice(0, offset).concat(res.items) : res.items
      root.subscriptionsLoaded = true
      root.subscriptionsTotal = res.total
      if (onDone) onDone(root.subscriptions)
    }, onError)
  }

  function addSubscription(name, url, onDone, onError) {
    return sendRequest("subscriptions.add", { revision: root.revision, name: name, url: url }, function(res) {
      applySnapshot(res)
      listSubscriptions()
      if (onDone) onDone(res)
    }, onError)
  }

  function removeSubscription(id, onDone, onError) {
    return sendRequest("subscriptions.remove", { revision: root.revision, id: id }, function(res) {
      applySnapshot(res)
      listSubscriptions()
      listServers()
      if (onDone) onDone(res)
    }, onError)
  }

  function refreshSubscription(id, onDone, onError) {
    var params = { revision: root.revision }
    if (id) params.id = id
    return sendRequest("subscriptions.refresh", params, function(res) {
      applySnapshot(res)
      listSubscriptions()
      listServers()
      if (onDone) onDone(res)
    }, onError)
  }

  function enableSubscription(id, enabled, onDone, onError) {
    return sendRequest("subscriptions.enable", { revision: root.revision, id: id, enabled: enabled }, function(res) {
      applySnapshot(res)
      listSubscriptions()
      listServers()
      if (onDone) onDone(res)
    }, onError)
  }

  // Free Pool
  function listFree(offset, limit, onDone, onError) {
    return sendRequest("free.list", { offset: offset || 0, limit: limit || 100 }, function(res) {
      if (!root.validPage(res)) {
        root.setLastError("error.protocol", [], "", "free.list")
        if (onError) onError({ code: "invalid_response", message: root.lastError })
        return
      }
      root.freeServers = offset > 0 ? root.freeServers.slice(0, offset).concat(res.items) : res.items
      root.freeTotal = res.total
      if (!offset) { root.freeVerification = null; root.freeTest = null }
      if (onDone) onDone(root.freeServers)
    }, onError)
  }

  function refreshFree(onDone, onError) {
    return sendRequest("free.refresh", {}, function(res) {
      listFree()
      if (onDone) onDone(res)
    }, onError)
  }

  function testFree(id, onDone, onError) {
    root.freeTest = null
    return sendRequest("free.test", { id: id }, function(res) {
      root.freeTest = res
      if (res && res.id) {
        var copy = root.freeServers.slice()
        for (var i = 0; i < copy.length; i++) {
          if (copy[i].id === res.id) {
            copy[i].latencyMs = res.latencyMs
            break
          }
        }
        root.freeServers = copy
      }
      if (onDone) onDone(res)
    }, function(err) {
      root.freeServers = root.freeServers.map(function(item) { return item.id === id ? Object.assign({}, item, { latencyMs: null }) : item })
      root.freeTest = { id: id, errorCode: err.code || "unknown_error" }
      if (onError) onError(err)
    })
  }

  function verifyFree(id, onDone, onError) {
    root.freeVerification = null
    return sendRequest("free.verify", { id: id }, function(res) {
      root.freeVerification = res
      // A negative retry supersedes any previous verification for this row.
      var verified = res && res.id === id && res.ok === true
      root.freeServers = root.freeServers.map(function(item) {
        return item.id === id ? Object.assign({}, item, {
          status: verified ? "verified" : "unverified", latencyMs: verified ? res.latencyMs : null
        }) : item
      })
      if (onDone) onDone(res)
    }, function(err) {
      root.freeServers = root.freeServers.map(function(item) {
        return item.id === id ? Object.assign({}, item, { status: "unverified", latencyMs: null }) : item
      })
      root.freeVerification = { id: id, ok: false, error: err.message, errorKey: err.messageKey || root.errorTranslationKey(err.code) }
      if (onError) onError(err)
    })
  }

  function applyFree(id, onDone, onError) {
    return sendRequest("free.apply", { revision: root.revision, id: id }, function(res) {
      applySnapshot(res)
      listServers()
      if (onDone) onDone(res)
    }, onError)
  }

  // Apps & Routing
  // apps.list has no revision on the wire and apps.set replaces a whole list.
  // Never edit data from an earlier snapshot or infer an empty list on failure.
  function getApps(onDone, onError, readbackMode) {
    var read = {revision: root.revision, readbackMode: readbackMode}
    root.appsRead = read
    root.appsLoadFailed = false
    root.appsLoaded = false
    function failed(err) {
      if (root.appsRead === read) {
        root.appsRead = null
        root.appsLoadFailed = true
      }
      if (onError) onError(err)
    }
    function validNames(names) {
      return Array.isArray(names) && names.every(function(name) {
        return typeof name === "string" && name.trim().length > 0 && name.length <= 256
      })
    }
    return sendRequest("apps.list", {}, function(res) {
      if (root.appsRead !== read) return failed({code: "cancelled"})
      if (!root.snapshotLoaded || !read.revision || read.revision !== root.revision) return failed({code: "conflict"})
      if (!res || !validNames(res.include) || !validNames(res.exclude))
        return failed({code: "invalid_request", messageKey: "error.protocol"})
      root.apps = {
        include: res.include, exclude: res.exclude,
        running: Array.isArray(res.running) ? res.running : [],
        runningApps: Array.isArray(res.runningApps) ? res.runningApps : null
      }
      root.appsRevision = read.revision
      root.appsLoaded = true
      root.appsRead = null
      if (onDone) onDone(root.apps)
    }, failed)
  }

  function setApps(mode, names, onDone, onError) {
    if (!root.snapshotLoaded || !root.appsLoaded || !root.appsRevision || root.appsRevision !== root.revision ||
        root.routingAppsMode !== mode || root.superStrictMode || root.routingMode !== "split") {
      if (onError) onError({code: "conflict"})
      return null
    }
    return sendRequest("apps.set", { revision: root.appsRevision, mode: mode, names: names }, function(res) {
      if (!res || typeof res.revision !== "string" || !res.revision) {
        root.appsLoaded = false
        root.appsLoadFailed = true
        if (onError) onError({code: "invalid_snapshot"})
        return
      }
      applySnapshot(res)
      root.getApps(null, null, mode)
      if (onDone) onDone(res)
    }, onError)
  }

  function setRouting(routingMode, routingAppsMode, onDone, onError) {
    return sendRequest("routing.set", {
      revision: root.revision,
      routingMode: routingMode,
      routingAppsMode: routingAppsMode
    }, function(res) {
      applySnapshot(res)
      if (onDone) onDone(res)
    }, onError)
  }

  // Profiles
  function listProfiles(onDone, onError) {
    return sendRequest("profiles.list", {}, function(res) {
      root.profiles = (res && res.items) ? res.items : []
      if (onDone) onDone(root.profiles)
    }, onError)
  }

  function selectProfiles(ids, onDone, onError) {
    return sendRequest("profiles.select", { revision: root.revision, ids: ids }, function(res) {
      applySnapshot(res)
      listProfiles()
      if (onDone) onDone(res)
    }, onError)
  }

  function refreshProfiles(onDone, onError) {
    return sendRequest("profiles.refresh", {}, function(res) {
      listProfiles()
      if (onDone) onDone(res)
    }, onError)
  }

  // Rules
  function getRules(onDone, onError) {
    var read = {revision: root.revision}
    root.rulesRead = read
    root.rulesRevision = ""
    function failed(err) {
      if (root.rulesRead === read) {
        root.rulesRead = null
        if (!onError) root.setLastError(err.messageKey || root.errorTranslationKey(err.code) || "error.generic", [], "", "rules.get")
      }
      if (onError) onError(err)
    }
    return sendRequest("rules.get", {}, function(res) {
      if (root.rulesRead !== read) return failed({code: "cancelled"})
      if (!root.snapshotLoaded || !read.revision || read.revision !== root.revision) return failed({code: "conflict"})
      if (!res || typeof res.text !== "string" || ["toggles_first", "custom_first"].indexOf(res.priority) < 0)
        return failed({code: "invalid_request", messageKey: "error.protocol"})
      root.rules = {text: res.text, priority: res.priority}
      root.rulesRevision = read.revision
      root.rulesRead = null
      if (onDone) onDone(root.rules)
    }, failed)
  }

  function acknowledgeRules(res, onDone, onError) {
    if (!res || !res.revision || typeof res.revision !== "string") {
      root.rulesRevision = ""
      if (onError) onError({code: "rules_readback_failed"})
      return
    }
    applySnapshot(res)
    getRules(function() {
      if (onDone) onDone(res)
    }, function() {
      if (onError) onError({code: "rules_readback_failed"})
    })
  }

  function setRules(text, priority, onDone, onError) {
    return sendRequest("rules.set", {
      revision: root.revision,
      text: text,
      priority: priority
    }, function(res) {
      root.acknowledgeRules(res, onDone, onError)
    }, onError)
  }

  function importRules(text, format, onDone, onError) {
    return sendRequest("rules.import", {
      revision: root.revision,
      text: text,
      format: format || "json"
    }, function(res) {
      root.acknowledgeRules(res, onDone, onError)
    }, onError)
  }

  function exportRules(format, onDone, onError) {
    return sendRequest("rules.export", { format: format || "json" }, function(res) {
      if (onDone) onDone(res ? res.text : "")
    }, onError)
  }

  // Custom Configurations
  function listCustom(onDone, onError) {
    var revision = root.revision
    root.customRevision = ""
    return sendRequest("custom.list", {}, function(res) {
      if (revision !== root.revision || !res || !Array.isArray(res.items) ||
          res.items.some(function(row) { return !row || !row.id || typeof row.name !== "string" })) {
        var key = revision !== root.revision ? "error.conflict" : "error.protocol"
        if (onError) onError({code: revision !== root.revision ? "conflict" : "invalid_request", messageKey: key})
        else root.setLastError(key, [], "", "custom.list")
        return
      }
      root.customRevision = revision
      root.customConfigs = res.items
      if (onDone) onDone(root.customConfigs)
    }, onError)
  }

  function importCustom(name, text, onDone, onError) {
    return sendRequest("custom.import", {
      revision: root.revision,
      name: name,
      text: text
    }, function(res) {
      applySnapshot(res)
      listCustom()
      if (onDone) onDone(res)
    }, onError)
  }

  function selectCustom(id, onDone, onError) {
    return sendRequest("custom.select", { revision: root.revision, id: id }, function(res) {
      applySnapshot(res)
      listCustom()
      if (onDone) onDone(res)
    }, onError)
  }

  function removeCustom(id, onDone, onError) {
    return sendRequest("custom.remove", { revision: root.revision, id: id }, function(res) {
      applySnapshot(res)
      listCustom()
      if (onDone) onDone(res)
    }, onError)
  }

  // Settings
  function hasCurrentSettings() {
    return !!(root.snapshotLoaded && root.revision && root.settingsData &&
      root.settingsData.revision === root.revision && !root.settingsRead && !root.settingsSaving)
  }

  function getSettings(onDone, onError) {
    // Protocol v1 omits the revision on settings.get. Discard a read if
    // another one supersedes it or the session changes while it is pending.
    var read = { revision: root.revision }
    root.settingsRead = read
    root.settingsData = null
    function failed(err) {
      if (root.settingsRead === read) {
        root.settingsRead = null
        if (!onError) root.setLastError(err.messageKey || root.errorTranslationKey(err.code) || "error.generic", [], "", "settings.get")
      }
      if (onError) onError(err)
    }
    return sendRequest("settings.get", {}, function(res) {
      if (root.settingsRead !== read) return failed({ code: "cancelled" })
      if (!root.snapshotLoaded || !read.revision || root.revision !== read.revision)
        return failed({ code: "conflict" })
      if (!res || typeof res.strictDns !== "boolean")
        return failed({ code: "invalid_request", messageKey: "error.protocol" })
      root.settingsData = {
        revision: read.revision,
        mtu: res.mtu !== undefined ? res.mtu : 1420,
        ipv6Enabled: res.ipv6Enabled === true,
        strictRoute: res.strictRoute === true,
        superStrictMode: res.superStrictMode === true,
        strictDns: res.strictDns,
        dnsMode: res.dnsMode || "vpn_only",
        dnsModeOverride: res.dnsModeOverride !== undefined ? res.dnsModeOverride : (res.dnsMode || "vpn_only"),
        dnsModeSemantics: res.dnsModeSemantics || null,
        bypassRussianTraffic: res.bypassRussianTraffic !== false,
        blockAds: res.blockAds === true,
        dnsLeakLockdown: res.dnsLeakLockdown === true,
        routeExcludeAddress: Array.isArray(res.routeExcludeAddress) ? res.routeExcludeAddress : []
      }
      root.settingsRead = null
      if (onDone) onDone(root.settingsData)
    }, failed)
  }

  function setSettings(values, onDone, onError) {
    if (!root.hasCurrentSettings()) {
      if (onError) onError({ code: root.settingsSaving ? "busy" : "conflict" })
      return null
    }
    var expectedStrictDns = values.strictDns === undefined ? root.settingsData.strictDns : values.strictDns
    root.settingsSaving = true
    function failed(err) {
      root.settingsSaving = false
      if (err.code === "conflict") root.settingsData = null
      if (onError) onError(err)
      else root.setLastError(err.messageKey || root.errorTranslationKey(err.code) || "form.failed", [], "", "settings.set")
    }
    return sendRequest("settings.set", {
      revision: root.settingsData.revision,
      values: values
    }, function(res) {
      if (!res || !res.revision || typeof res.revision !== "string") {
        root.settingsData = null
        return failed({ code: "invalid_request", messageKey: "error.protocol" })
      }
      applySnapshot(res)
      getSettings(function(saved) {
        if (saved.strictDns !== expectedStrictDns)
          return failed({ code: "conflict" })
        root.settingsSaving = false
        if (onDone) onDone(res)
      }, failed)
    }, failed)
  }

  // Diagnostics
  function checkDiagnostics(onDone, onError) {
    return sendRequest("diagnostics.check", {}, function(res) {
      root.diagnosticsItems = (res && res.items) ? res.items : []
      if (onDone) onDone(root.diagnosticsItems)
    }, onError)
  }

  function exportDiagnostics(onDone, onError) {
    root.diagnosticsExportPath = ""
    return sendRequest("diagnostics.export", {}, function(res) {
      root.diagnosticsExportPath = (res && res.path) ? res.path : ""
      if (onDone) onDone(root.diagnosticsExportPath)
    }, onError)
  }
}
