import AppKit
import Post
import WebKit

@main @MainActor
final class App: NSObject, NSApplicationDelegate, NSWindowDelegate, WKScriptMessageHandlerWithReply,
  WKNavigationDelegate
{
  static func main() {
    let app = NSApplication.shared
    let delegate = App()
    app.setActivationPolicy(.regular)
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
  }
  var box: Mailbox!
  var window: NSWindow!
  var web: WKWebView!
  private(set) var statusItem: NSStatusItem!
  var worker: Task<Void, Never>?
  var timer: Timer?
  var stopping = false
  var lastSnapshot = ""
  var lock: Int32 = -1
  var root = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(
    "Library/Application Support/Tegami")
  var html: URL!
  var ready = false
  var oldBadge = false
  private var updateDownload: URL?

  func applicationDidFinishLaunching(_ notification: Notification) {
    umask(0o077)
    let preview = [
      "local.tegami.origin-preview": "Tegami Origin Preview",
      "local.tegami.cities-preview": "Tegami Cities",
    ][Bundle.main.bundleIdentifier ?? ""]
    if let preview { root = root.deletingLastPathComponent().appendingPathComponent(preview) }
    #if DEBUG
      if let path = ProcessInfo.processInfo.environment["TEGAMI_TEST_ROOT"] {
        root = URL(fileURLWithPath: path)
      }
    #endif
    do {
      try FileManager.default.createDirectory(
        at: root, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
      lock = Darwin.open(root.appendingPathComponent("session.lock").path, O_CREAT | O_RDWR, 0o600)
      guard lock >= 0, flock(lock, LOCK_EX | LOCK_NB) == 0 else {
        NSRunningApplication.runningApplications(
          withBundleIdentifier: Bundle.main.bundleIdentifier ?? ""
        ).first { $0 != NSRunningApplication.current }?.activate()
        NSApp.terminate(nil)
        return
      }
      let resources = Bundle.main.resourceURL!
      box = try Mailbox(
        directory: root, template: resources.appendingPathComponent("settings.example"))
      html = resources.appendingPathComponent("Web/index.html")
      guard FileManager.default.fileExists(atPath: html.path) else {
        throw CocoaError(.fileReadNoSuchFile)
      }
      setUpMenu()
      let cfg = WKWebViewConfiguration()
      cfg.websiteDataStore = .nonPersistent()
      cfg.userContentController.addScriptMessageHandler(self, contentWorld: .page, name: "post")
      web = WKWebView(frame: .zero, configuration: cfg)
      web.navigationDelegate = self
      web.allowsLinkPreview = false
      window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 1140, height: 760),
        styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered,
        defer: false)
      window.minSize = NSSize(width: 830, height: 590)
      window.title = preview ?? "Tegami"
      window.titlebarAppearsTransparent = true
      window.backgroundColor = NSColor(srgbRed: 0.992, green: 0.988, blue: 0.976, alpha: 1)
      window.isReleasedWhenClosed = false
      window.delegate = self
      let minimize = window.standardWindowButton(.miniaturizeButton)
      minimize?.target = self
      minimize?.action = #selector(tuckAway)
      minimize?.toolTip = "收起到菜单栏（⌘M）"
      setUpStatusItem()
      window.contentView = web
      window.center()
      #if DEBUG
        if ProcessInfo.processInfo.environment["TEGAMI_TEST_ROOT"] == nil {
          window.setFrameAutosaveName("TegamiMailbox")
        }
      #else
        window.setFrameAutosaveName("TegamiMailbox")
      #endif
      web.loadFileURL(html, allowingReadAccessTo: html.deletingLastPathComponent())
      present()
      refresh()
      timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
        Task { @MainActor in self?.pulse() }
      }
      NSWorkspace.shared.notificationCenter.addObserver(
        self, selector: #selector(pulse), name: NSWorkspace.didWakeNotification, object: nil)
    } catch {
      let alert = NSAlert()
      alert.messageText = "无法打开本机信箱"
      alert.informativeText = "请检查应用是否完整，以及个人目录的读写权限。原有信件不会被重置。"
      alert.runModal()
      NSApp.terminate(nil)
    }
  }
  func setUpMenu() {
    let menu = NSMenu()
    func group(_ name: String) -> NSMenu {
      let item = NSMenuItem()
      menu.addItem(item)
      let sub = NSMenu(title: name)
      item.submenu = sub
      return sub
    }
    let app = group("Tegami")
    app.addItem(
      withTitle: "关于 Tegami", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
      keyEquivalent: "")
    app.addItem(withTitle: "检查更新…", action: #selector(checkUpdates), keyEquivalent: "").target = self
    app.addItem(withTitle: "打开模型配置…", action: #selector(editSettings), keyEquivalent: ",").target =
      self
    app.addItem(withTitle: "显示信箱文件夹", action: #selector(reveal), keyEquivalent: "").target = self
    app.addItem(.separator())
    app.addItem(
      withTitle: "隐藏 Tegami", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
    app.addItem(
      withTitle: "退出 Tegami", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    let file = group("信箱")
    file.addItem(withTitle: "打开信箱", action: #selector(present), keyEquivalent: "o").target = self
    file.addItem(
      withTitle: "关闭窗口", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
    let edit = group("编辑")
    for (name, command, key) in [
      ("撤销", "undo:", "z"), ("重做", "redo:", "Z"), ("剪切", "cut:", "x"), ("复制", "copy:", "c"),
      ("粘贴", "paste:", "v"), ("全选", "selectAll:", "a"),
    ] {
      edit.addItem(withTitle: name, action: NSSelectorFromString(command), keyEquivalent: key)
    }
    let windows = group("窗口")
    windows.addItem(
      withTitle: "收起到菜单栏", action: #selector(tuckAway), keyEquivalent: "m"
    ).target = self
    NSApp.windowsMenu = windows
    NSApp.mainMenu = menu
  }
  func setUpStatusItem() {
    statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let button = statusItem.button
    button?.image = NSImage(systemSymbolName: "envelope", accessibilityDescription: "Tegami 信箱")
    button?.image?.isTemplate = true
    button?.toolTip = "Tegami 信箱"
    button?.setAccessibilityLabel("Tegami 信箱")
    let menu = NSMenu(title: "Tegami")
    menu.delegate = self
    statusItem.menu = menu
  }

  @objc func tuckAway() {
    guard window.isVisible else { return }
    window.performClose(nil)
    if !window.isVisible { NSApp.hide(nil) }
  }
  @objc func editSettings() {
    present()
    web.evaluateJavaScript("window.showModelSettings?.();void 0")
  }
  @objc func checkUpdates() {
    present()
    web.evaluateJavaScript("window.checkUpdates?.();void 0")
  }
  func editConfigFile() {
    let url = root.appendingPathComponent(".env")
    NSWorkspace.shared.open(
      [url], withApplicationAt: URL(fileURLWithPath: "/System/Applications/TextEdit.app"),
      configuration: NSWorkspace.OpenConfiguration())
  }
  @objc func reveal() { NSWorkspace.shared.open(root) }
  @objc func present() {
    if NSApp.isHidden { NSApp.unhide(nil) }
    if window?.isMiniaturized == true { window.deminiaturize(nil) }
    window?.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    present()
    pulse()
    return true
  }
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
  func windowWillClose(_ notification: Notification) {
    web.evaluateJavaScript("window.flushDraft?.();void 0")
  }
  func applicationDidBecomeActive(_ notification: Notification) { if ready { pulse() } }
  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    guard ready, !stopping else { return .terminateNow }
    stopping = true
    timer?.invalidate()
    worker?.cancel()
    box.stop()
    web.callAsyncJavaScript("await window.flushDraft?.()", arguments: [:], in: nil, in: .page) {
      result in
      if case .failure = result {
        let alert = NSAlert()
        alert.messageText = "草稿未能确认保存"
        alert.informativeText = "请先复制尚未保存的文字。"
        alert.addButton(withTitle: "返回信箱")
        alert.addButton(withTitle: "仍然退出")
        if alert.runModal() == .alertFirstButtonReturn {
          self.stopping = false
          self.timer = Timer.scheduledTimer(
            timeInterval: 15, target: self, selector: #selector(self.pulse), userInfo: nil,
            repeats: true)
          self.present()
          sender.reply(toApplicationShouldTerminate: false)
          return
        }
      }
      sender.reply(toApplicationShouldTerminate: true)
    }
    return .terminateLater
  }
  func webView(
    _ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
    decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
  ) {
    let allowed =
      action.request.url?.isFileURL == true && action.request.url?.path == html.path
      && action.targetFrame?.isMainFrame == true
    #if DEBUG
      print("navigation", allowed)
      fflush(stdout)
    #endif
    decisionHandler(allowed ? .allow : .cancel)
  }
  func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
    ready = false
    web.loadFileURL(html, allowingReadAccessTo: html.deletingLastPathComponent())
  }
  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    ready = true
    pulse()
    #if DEBUG
      print("ready")
      fflush(stdout)
    #endif
    #if DEBUG
      if ProcessInfo.processInfo.environment["TEGAMI_TEST_ROOT"] != nil { smoke() }
    #endif
  }
  func userContentController(
    _ userContentController: WKUserContentController, didReceive message: WKScriptMessage,
    replyHandler: @escaping (Any?, String?) -> Void
  ) {
    guard message.frameInfo.isMainFrame, let raw = message.body as? String else {
      replyHandler(nil, "无效请求")
      return
    }
    do {
      if raw == "checkUpdate" {
        updateDownload = nil
        Task {
          do {
            let current = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
            let result = try await UpdateCheck.check(current: current)
            updateDownload = result.download
            replyHandler(String(decoding: try JSONEncoder().encode(result), as: UTF8.self), nil)
          } catch {
            replyHandler(nil, "暂时无法检查更新")
          }
        }
        return
      }
      if raw == "downloadUpdate" {
        guard let updateDownload, NSWorkspace.shared.open(updateDownload) else {
          replyHandler(nil, "无法打开下载链接")
          return
        }
        replyHandler("{}", nil)
        return
      }
      if raw == "config" {
        editConfigFile()
        replyHandler("{}", nil)
        return
      }
      if raw.hasPrefix("connection:") {
        let edit = String(raw.dropFirst("connection:".count))
        Task {
          do {
            let state = try await box.saveConnection(edit)
            lastSnapshot = state
            replyHandler(state, nil)
            runWorker()
          } catch {
            refresh()
            replyHandler(nil, Mailbox.describe(error))
          }
        }
        return
      }
      if raw == "directory" {
        reveal()
        replyHandler("{}", nil)
        return
      }
      if raw.contains("\"op\":\"start\"") || raw.contains("\"op\":\"retry\"") { box.reload() }
      let s = try box.message(raw)
      if s != "{}" {
        lastSnapshot = s
        badge()
      }
      replyHandler(s, nil)
      if s != "{}" && ready { runWorker() }
    } catch { replyHandler(nil, Mailbox.describe(error)) }
  }
  func badge() {
    guard let unread = try? box.unread(), oldBadge != unread else { return }
    oldBadge = unread
    let path = Bundle.main.resourceURL!.appendingPathComponent(unread ? "unread.png" : "normal.png")
    NSApp.applicationIconImage = NSImage(contentsOf: path)
  }
  func refresh() {
    badge()
    guard ready, !stopping else { return }
    do {
      let s = try box.snapshot()
      if s != lastSnapshot {
        lastSnapshot = s
        web.callAsyncJavaScript(
          "window.update(JSON.parse(data))", arguments: ["data": s], in: nil, in: .page,
          completionHandler: nil)
      }
    } catch { web.evaluateJavaScript("window.failure?.('无法读取本机信箱')") }
  }
  @objc func pulse() {
    guard !stopping else { return }
    box.reload()
    if box.needsRefresh { refresh() }
    runWorker()
  }
  func runWorker() {
    #if DEBUG
      if ProcessInfo.processInfo.environment["TEGAMI_TEST_ROOT"] != nil { return }
    #endif
    guard worker == nil, !stopping else { return }
    worker = Task {
      defer { worker = nil }
      do {
        while !Task.isCancelled {
          let more = try await box.tick()
          if more || box.needsRefresh { refresh() }
          if !more { break }
          try await Task.sleep(nanoseconds: 250_000_000)
        }
      } catch is CancellationError {} catch {
        _ = try? await web.evaluateJavaScript("window.failure?.('后台暂时无法保存进度，请检查本机存储')")
      }
    }
  }
}
