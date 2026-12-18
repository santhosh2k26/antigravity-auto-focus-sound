import Cocoa
import FlutterMacOS
import ApplicationServices
import AudioToolbox

/// Native macOS monitor using NSWorkspace notifications, Accessibility
/// permission checks (AXIsProcessTrusted), and targeted CGEvent key dispatch.
final class FocusMonitorPlugin: NSObject, FlutterStreamHandler {
  static let methodChannelName = "com.antigravity.autofocus/monitor"
  static let eventChannelName = "com.antigravity.autofocus/events"

  private var eventSink: FlutterEventSink?
  private var workspaceObserver: NSObjectProtocol?
  private var pendingFocusWorkItem: DispatchWorkItem?

  private var isMonitoring = false
  private var autoFocusEnabled = true
  private var activationDelayMs = 150
  private var shortcutKeyCode: Int = 0x25 // 'L'
  private var shortcutCtrl = false
  private var shortcutMeta = true
  private var shortcutAlt = false
  private var shortcutShift = false
  private var shortcutIsSafe = true

  private var wasAntigravityActive = false
  private var lastActivePid: pid_t = 0

  static func register(with registrar: FlutterPluginRegistry) {
    let instance = FocusMonitorPlugin()
    let messenger = registrar.messenger(forPlugin: "FocusMonitorPlugin")
    let methodChannel = FlutterMethodChannel(
      name: methodChannelName,
      binaryMessenger: messenger
    )
    let eventChannel = FlutterEventChannel(
      name: eventChannelName,
      binaryMessenger: messenger
    )
    eventChannel.setStreamHandler(instance)

    methodChannel.setMethodCallHandler { call, result in
      instance.handle(call: call, result: result)
    }
  }

  private func handle(call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "startMonitoring":
      if let args = call.arguments as? [String: Any] {
        applySettings(args)
      }
      startMonitoring()
      result(nil)

    case "stopMonitoring":
      stopMonitoring()
      result(nil)

    case "updateSettings":
      if let args = call.arguments as? [String: Any] {
        applySettings(args)
      }
      result(nil)

    case "checkAccessibilityPermission":
      let trusted = AXIsProcessTrusted()
      result(trusted)

    case "requestAccessibilityPermission":
      let options = [
        kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true
      ] as CFDictionary
      _ = AXIsProcessTrustedWithOptions(options)
      result(nil)

    case "openAccessibilitySettings":
      if let url = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
      ) {
        NSWorkspace.shared.open(url)
      }
      result(nil)

    case "triggerFocusIfActive":
      if let args = call.arguments as? [String: Any],
         let shortcut = args["shortcut"] as? [String: Any] {
        applyShortcut(shortcut)
      }
      guard let front = NSWorkspace.shared.frontmostApplication,
            isAntigravityApp(front) else {
        result(false)
        return
      }
      let ok = sendShortcut(toPid: front.processIdentifier)
      result(ok)

    case "playTestTypingSound":
      AudioServicesPlaySystemSound(1104)
      result(nil)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func applySettings(_ args: [String: Any]) {
    if let enabled = args["autoFocusEnabled"] as? Bool {
      autoFocusEnabled = enabled
      if !enabled {
        pendingFocusWorkItem?.cancel()
        pendingFocusWorkItem = nil
      }
    }
    if let delay = args["activationDelayMs"] as? Int {
      activationDelayMs = max(50, min(1500, delay))
    }
    if let shortcut = args["shortcut"] as? [String: Any] {
      applyShortcut(shortcut)
    }
  }

  private func applyShortcut(_ shortcut: [String: Any]) {
    shortcutKeyCode = shortcut["keyCode"] as? Int ?? 0x25
    shortcutCtrl = shortcut["ctrl"] as? Bool ?? false
    shortcutMeta = shortcut["meta"] as? Bool ?? true
    shortcutAlt = shortcut["alt"] as? Bool ?? false
    shortcutShift = shortcut["shift"] as? Bool ?? false
    shortcutIsSafe = shortcut["isSafe"] as? Bool ?? true
  }

  private func startMonitoring() {
    stopMonitoring()
    isMonitoring = true

    if let front = NSWorkspace.shared.frontmostApplication {
      wasAntigravityActive = isAntigravityApp(front)
      lastActivePid = front.processIdentifier
      emitAppChanged(front)
    }

    workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.didActivateApplicationNotification,
      object: nil,
      queue: .main
    ) { [weak self] notification in
      guard let self = self, self.isMonitoring else { return }
      guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey]
              as? NSRunningApplication else { return }
      self.handleActivatedApp(app)
    }
  }

  private func stopMonitoring() {
    isMonitoring = false
    pendingFocusWorkItem?.cancel()
    pendingFocusWorkItem = nil
    if let observer = workspaceObserver {
      NSWorkspace.shared.notificationCenter.removeObserver(observer)
      workspaceObserver = nil
    }
    wasAntigravityActive = false
  }

  private func handleActivatedApp(_ app: NSRunningApplication) {
    emitAppChanged(app)

    let isAntigravity = isAntigravityApp(app)
    let transitionedToAntigravity = isAntigravity && !wasAntigravityActive
    let switchedAntigravityInstance =
      isAntigravity && wasAntigravityActive && app.processIdentifier != lastActivePid

    wasAntigravityActive = isAntigravity
    lastActivePid = app.processIdentifier

    if !isAntigravity {
      pendingFocusWorkItem?.cancel()
      pendingFocusWorkItem = nil
      return
    }

    guard (transitionedToAntigravity || switchedAntigravityInstance),
          autoFocusEnabled else {
      return
    }

    scheduleFocus(forPid: app.processIdentifier)
  }

  private func scheduleFocus(forPid targetPid: pid_t) {
    pendingFocusWorkItem?.cancel()
    let workItem = DispatchWorkItem { [weak self] in
      guard let self = self,
            self.isMonitoring,
            self.autoFocusEnabled else { return }

      // Re-verify frontmost app before dispatching any keystrokes.
      guard let front = NSWorkspace.shared.frontmostApplication,
            front.processIdentifier == targetPid,
            self.isAntigravityApp(front) else {
        return
      }

      let axResult = self.inspectAndFocusViaAccessibility(pid: targetPid)
      if axResult.alreadyFocused {
        return
      }
      if axResult.focusedViaAx {
        self.eventSink?(["type": "focusTriggered"])
        return
      }

      // Fallback: Trigger our non-toggling IDE command (Cmd+Alt+Shift+F12 ->
      // antigravity.panel.focus) so the chat box is ALWAYS focused and NEVER
      // toggled closed/hidden.
      let flags: CGEventFlags = [.maskCommand, .maskAlternate, .maskShift]
      if self.sendKeyEvent(keyCode: 0x6F, flags: flags, toPid: targetPid) {
        self.eventSink?(["type": "focusTriggered"])
      }
    }
    pendingFocusWorkItem = workItem
    DispatchQueue.main.asyncAfter(
      deadline: .now() + .milliseconds(activationDelayMs),
      execute: workItem
    )
  }

  private func sendShortcut(toPid pid: pid_t) -> Bool {
    guard shortcutIsSafe else {
      eventSink?(["type": "error", "message": "Blocked unsafe shortcut."])
      return false
    }

    let trusted = AXIsProcessTrusted()
    eventSink?(["type": "permissionChanged", "granted": trusted])
    guard trusted else {
      eventSink?([
        "type": "error",
        "message": "Accessibility permission is required to send focus shortcuts on macOS."
      ])
      return false
    }

    guard let source = CGEventSource(stateID: .hidSystemState) else {
      return false
    }

    var flags: CGEventFlags = []
    if shortcutCtrl { flags.insert(.maskControl) }
    if shortcutAlt { flags.insert(.maskAlternate) }
    if shortcutShift { flags.insert(.maskShift) }
    if shortcutMeta { flags.insert(.maskCommand) }

    return sendKeyEvent(keyCode: CGKeyCode(shortcutKeyCode), flags: flags, toPid: pid)
  }

  private func sendKeyEvent(keyCode: CGKeyCode, flags: CGEventFlags, toPid pid: pid_t) -> Bool {
    guard let source = CGEventSource(stateID: .hidSystemState) else {
      return false
    }
    guard let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
          let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false) else {
      return false
    }
    keyDown.flags = flags
    keyUp.flags = flags
    keyDown.postToPid(pid)
    keyUp.postToPid(pid)
    return true
  }

  private struct AxFocusResult {
    var alreadyFocused = false
    var focusedViaAx = false
    var isTerminalOrEditor = false
  }

  private func inspectAndFocusViaAccessibility(pid: pid_t) -> AxFocusResult {
    var result = AxFocusResult()
    guard AXIsProcessTrusted() else { return result }

    let appEl = AXUIElementCreateApplication(pid)
    var focusedObj: CFTypeRef?
    if AXUIElementCopyAttributeValue(appEl, kAXFocusedUIElementAttribute as CFString, &focusedObj) == .success,
       let focusedEl = focusedObj {
      let axFocused = focusedEl as! AXUIElement
      if isChatInputAxElement(axFocused) {
        result.alreadyFocused = true
        return result
      }
      if isTerminalOrEditorAxElement(axFocused) {
        result.isTerminalOrEditor = true
      }
    }

    // Bounded BFS to find the Antigravity chat input element directly.
    var queue: [(AXUIElement, Int)] = [(appEl, 0)]
    var visited = 0
    while !queue.isEmpty && visited < 400 {
      let (current, depth) = queue.removeFirst()
      visited += 1
      if isChatInputAxElement(current) {
        if AXUIElementSetAttributeValue(current, kAXFocusedAttribute as CFString, kCFBooleanTrue) == .success {
          result.focusedViaAx = true
          return result
        }
      }
      if depth < 12 {
        var childrenObj: CFTypeRef?
        if AXUIElementCopyAttributeValue(current, kAXChildrenAttribute as CFString, &childrenObj) == .success,
           let children = childrenObj as? [AXUIElement] {
          for child in children {
            queue.append((child, depth + 1))
          }
        }
      }
    }

    return result
  }

  private func axString(_ el: AXUIElement, _ attr: String) -> String {
    var val: CFTypeRef?
    if AXUIElementCopyAttributeValue(el, attr as CFString, &val) == .success,
       let str = val as? String {
      return str.lowercased()
    }
    return ""
  }

  private func isTerminalOrEditorAxElement(_ el: AXUIElement) -> Bool {
    let title = axString(el, kAXTitleAttribute)
    let desc = axString(el, kAXDescriptionAttribute)
    let domClass = axString(el, "AXDOMClassList")
    return domClass.contains("xterm") ||
      domClass.contains("inputarea") ||
      domClass.contains("monaco") ||
      title.contains("terminal") ||
      desc.contains("terminal") ||
      desc.contains("editor")
  }

  private func isChatInputAxElement(_ el: AXUIElement) -> Bool {
    if isTerminalOrEditorAxElement(el) { return false }
    let role = axString(el, kAXRoleAttribute)
    guard role == (kAXTextAreaRole as String).lowercased() ||
          role == (kAXTextFieldRole as String).lowercased() else {
      return false
    }
    let placeholder = axString(el, kAXPlaceholderValueAttribute)
    let desc = axString(el, kAXDescriptionAttribute)
    let title = axString(el, kAXTitleAttribute)
    let combined = "\(placeholder) \(desc) \(title)"
    return combined.contains("ask anything") ||
      combined.contains("chat") ||
      combined.contains("message") ||
      combined.contains("prompt")
  }

  private func isAntigravityApp(_ app: NSRunningApplication) -> Bool {
    let bundle = (app.bundleIdentifier ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    let name = (app.localizedName ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

    let excluded = [
      "com.apple.finder",
      "com.apple.safari",
      "com.google.chrome",
      "com.microsoft.edgemac",
      "org.mozilla.firefox",
      "finder",
      "safari",
      "google chrome",
    ]
    if excluded.contains(bundle) || excluded.contains(name) {
      return false
    }
    if bundle.contains("autofocus") || name.contains("auto-focus") {
      return false
    }
    if bundle == "com.google.antigravity-ide" ||
       bundle == "com.google.antigravity" ||
       bundle == "com.google.antigravity.ide" ||
       bundle.hasPrefix("com.google.antigravity") {
      return true
    }
    return name == "antigravity" || name == "antigravity ide" || name == "antigravity 2.0"
  }

  private func emitAppChanged(_ app: NSRunningApplication) {
    eventSink?([
      "type": "appChanged",
      "bundleIdentifier": app.bundleIdentifier ?? "",
      "localizedName": app.localizedName ?? "Unknown",
    ])
  }

  // MARK: - FlutterStreamHandler

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    self.eventSink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    self.eventSink = nil
    return nil
  }
}
