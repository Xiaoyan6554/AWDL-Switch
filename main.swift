import AppKit
import Darwin
import ServiceManagement

enum Link: String {
  case up = "开"
  case down = "关"
  case missing = "?"
  var label: String {
    switch self {
    case .up: return "AWDL 已开启"
    case .down: return "AWDL 已关闭"
    case .missing: return "未找到 awdl0 接口"
    }
  }
  var next: Link { self == .up ? .down : self == .down ? .up : .missing }
  static func read() -> Link {
    var ptr: UnsafeMutablePointer<ifaddrs>?
    guard getifaddrs(&ptr) == 0, let p = ptr else { return .missing }
    defer { freeifaddrs(p) }
    var cur: UnsafeMutablePointer<ifaddrs>? = p
    while let it = cur {
      if String(cString: it.pointee.ifa_name) == "awdl0" {
        return it.pointee.ifa_flags & UInt32(IFF_UP) == 0 ? .down : .up
      }
      cur = it.pointee.ifa_next
    }
    return .missing
  }
  var authorization: String? {
    switch self {
    case .down:
      return
        #"do shell script "/sbin/ifconfig awdl0 down" with administrator privileges with prompt "AWDL 开关要关闭苹果设备间的无线直连。隔空投送和连续互通功能可能暂时不可用。""#
    case .up:
      return
        #"do shell script "/sbin/ifconfig awdl0 up" with administrator privileges with prompt "AWDL 开关要重新开启苹果设备间的无线直连。""#
    case .missing: return nil
    }
  }
}
enum Change {
  case success, cancelled
  case failed(String)
}
func apply(_ target: Link, done: @escaping (Change) -> Void) {
  guard let request = target.authorization else {
    done(.failed("没有找到 AWDL 接口。"))
    return
  }
  let task = Process()
  let pipe = Pipe()
  task.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
  task.arguments = ["-e", request]
  task.standardError = pipe
  task.standardOutput = FileHandle.nullDevice
  task.terminationHandler = { process in
    let error = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    let result: Change =
      process.terminationStatus == 0
      ? .success
      : error.contains("(-128)") ? .cancelled : .failed(error.isEmpty ? "系统未完成切换，请稍后重试。" : error)
    DispatchQueue.main.async { done(result) }
  }
  do { try task.run() } catch { done(.failed(error.localizedDescription)) }
}
final class SwitchApp: NSObject, NSApplicationDelegate {
  var read: () -> Link = Link.read
  var change: (Link, @escaping (Change) -> Void) -> Void = apply
  var status: NSStatusItem!
  var busy = false, previous: Link?, lastAction: Link?
  var poller: Timer?
  var menu: NSMenu?
  var wakeToken: NSObjectProtocol?
  var testing = false
  func applicationDidFinishLaunching(_ notification: Notification) {
    let bundle = Bundle.main.bundleIdentifier
    if !testing, let id = bundle,
      NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: {
        $0.processIdentifier != getpid() && !$0.isTerminated
      })
    {
      NSApp.terminate(nil)
      return
    }
    if !testing {
      UserDefaults.standard.register(defaults: [
        "NSStatusItem Preferred Position AWDLSwitch": 312,
        "NSStatusItem Preferred Position Item-0": 312,
      ])
    }
    status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    if !testing { status.autosaveName = "AWDLSwitch" }
    guard let button = status.button else {
      NSApp.terminate(nil)
      return
    }
    button.target = self
    button.action = #selector(clicked(_:))
    button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    button.font = NSFont.systemFont(ofSize: 12, weight: .medium)
    button.imagePosition = .imageLeading
    refresh()
    let t = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.refresh() }
    t.tolerance = 0.25
    RunLoop.main.add(t, forMode: .common)
    poller = t
    wakeToken = NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
    ) { [weak self] _ in self?.refresh() }
    if testing { self.runChecks() }
  }
  func refresh() {
    let current = read()
    guard previous != current, !busy, let b = status.button else { return }
    previous = current
    b.image = nil
    b.title = "AWDL " + current.rawValue
    b.setAccessibilityLabel(current.label)
    var tip = current.label + "\n单击切换，右键查看更多选项"
    if lastAction == .down && current == .up { tip += "\n系统已重新开启 AWDL。" }
    b.toolTip = tip
  }
  @objc func clicked(_ sender: NSStatusBarButton) {
    guard !busy else { return }
    let event = NSApp.currentEvent
    if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true
      || event?.modifierFlags.contains(.option) == true || read() == .missing
    {
      showMenu(sender)
      return
    }
    toggle()
  }
  func makeMenu() -> NSMenu {
    let m = NSMenu()
    m.autoenablesItems = false
    func item(_ title: String, _ selector: Selector? = nil, _ symbol: String? = nil) -> NSMenuItem {
      let it = NSMenuItem(title: title, action: selector, keyEquivalent: "")
      it.target = self
      it.isEnabled = selector != nil
      if let s = symbol { it.image = NSImage(systemSymbolName: s, accessibilityDescription: nil) }
      m.addItem(it)
      return it
    }
    let current = read()
    _ = item(current.label, nil, "antenna.radiowaves.left.and.right")
    if current == .up && lastAction == .down { _ = item("系统已重新开启 AWDL") }
    if current != .missing {
      _ = item(current == .up ? "关闭 AWDL · 远程办公" : "开启 AWDL · 恢复互联", #selector(toggle), "power")
    } else {
      _ = item("重新检查", #selector(recheck), "arrow.clockwise")
    }
    m.addItem(.separator())
    let login = SMAppService.mainApp.status
    let option = item(login == .requiresApproval ? "登录时启动（等待批准）" : "登录时启动", #selector(loginAction))
    option.state = login == .enabled ? .on : login == .requiresApproval ? .mixed : .off
    _ = item("使用说明", #selector(help), "questionmark.circle")
    m.addItem(.separator())
    _ = item("退出 AWDL 开关", #selector(quit), "power.circle")
    return m
  }
  func showMenu(_ sender: NSStatusBarButton) {
    refresh()
    let m = makeMenu()
    menu = m
    sender.highlight(true)
    m.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height + 4), in: sender)
    sender.highlight(false)
    menu = nil
  }
  func message(_ title: String, _ detail: String) {
    NSApp.activate(ignoringOtherApps: true)
    let alert = NSAlert()
    alert.messageText = title
    alert.informativeText = detail
    alert.addButton(withTitle: "好")
    alert.runModal()
  }
  @objc func recheck() {
    previous = nil
    refresh()
  }
  @objc func toggle() {
    guard !busy else { return }
    let target = read().next
    guard target != .missing else {
      recheck()
      return
    }
    busy = true
    status.button?.title = "AWDL …"
    status.button?.image = nil
    status.button?.toolTip = "正在等待系统授权"
    change(target) { [weak self] outcome in
      guard let self else { return }
      self.busy = false
      if case .success = outcome { self.lastAction = target }
      self.recheck()
      switch outcome {
      case .success:
        if self.previous != target {
          self.message("未保持目标状态", "当前状态为「" + (self.previous?.label ?? "未知") + "」，系统可能已自动调整。")
        }
      case .cancelled: break
      case .failed(let msg): self.message("未能切换 AWDL", msg)
      }
    }
  }
  @objc func loginAction() {
    let service = SMAppService.mainApp
    do {
      switch service.status {
      case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
      case .enabled: try service.unregister()
      default:
        try service.register()
        if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
      }
    } catch { message("未能更改登录项", error.localizedDescription) }
  }
  @objc func help() {
    message(
      "AWDL 开关",
      "单击菜单栏按钮切换，右键打开选项。\n\n开　允许隔空投送、接力等功能使用无线直连。\n关　可能减少远程桌面的周期性卡顿，可能影响苹果设备之间的互联。\n\n切换时由 macOS 验证管理员身份。工具只操作 awdl0，不记录密码。按钮显示接口当前状态。系统可能自行恢复开启。\n\n退出不会改变当前状态。若要恢复互联，请先切回「开」。"
    )
  }
  @objc func quit() {
    if busy { return }
    if read() == .down {
      let alert = NSAlert()
      alert.messageText = "AWDL 仍处于关闭状态"
      alert.informativeText = "退出不会自动开启 AWDL。如需恢复，请取消退出，再单击菜单栏开关。"
      alert.addButton(withTitle: "取消")
      alert.addButton(withTitle: "保持关闭并退出")
      NSApp.activate(ignoringOtherApps: true)
      if alert.runModal() != .alertSecondButtonReturn { return }
    }
    NSApp.terminate(nil)
  }
  func runChecks() {
    let real = Link.read()
    precondition(status.button?.title == "AWDL " + real.rawValue)
    for state in [Link.up, Link.down] {
      var error: NSDictionary?
      let script = NSAppleScript(source: state.authorization!)!
      precondition(script.compileAndReturnError(&error))
    }
    var fake = Link.up
    read = { fake }
    recheck()
    precondition(status.button?.title == "AWDL 开")
    var calls = 0
    change = { target, done in
      calls += 1
      fake = target
      done(.success)
    }
    toggle()
    precondition(previous == .down && status.button?.title == "AWDL 关")
    precondition(makeMenu().items[1].title.contains("开启 AWDL"))
    toggle()
    precondition(previous == .up && calls == 2)
    change = { _, done in done(.cancelled) }
    toggle()
    precondition(previous == .up && !busy)
    fake = .missing
    recheck()
    toggle()
    precondition(previous == .missing && !busy)
    print(
      "CHECKS OK | " + real.label + " | " + String(Int(status.button!.window?.frame.width ?? 0))
        + " pt | menu, state, script syntax, cancellation, unavailable")
    NSApp.terminate(nil)
  }
}
let app = NSApplication.shared
let delegate = SwitchApp()
delegate.testing = CommandLine.arguments.contains("--self-test")
app.setActivationPolicy(.accessory)
app.delegate = delegate
app.run()
