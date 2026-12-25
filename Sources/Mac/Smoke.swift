#if DEBUG
  import AppKit
  import WebKit
  extension App {
    func smoke() {
      Task {
        do {
          let script = try String(
            contentsOf: root.appendingPathComponent("scenario.js"), encoding: .utf8)
          try await Task.sleep(nanoseconds: 800_000_000)
          let result: Any? = try await withCheckedThrowingContinuation { continuation in
            web.callAsyncJavaScript(script, arguments: [:], in: nil, in: .page) { result in
              continuation.resume(with: result)
            }
          }
          guard result != nil else { exit(1) }
          print("UI", result ?? "empty")
          try await Task.sleep(nanoseconds: 450_000_000)
          let shot = try await web.takeSnapshot(configuration: nil)
          let image = NSBitmapImageRep(data: shot.tiffRepresentation!)!
          try image.representation(using: .png, properties: [:])!.write(
            to: root.appendingPathComponent("screen.png"))
          guard let icon = statusItem.button, icon.image != nil, statusItem.isVisible,
            let menu = statusItem.menu,
            let yellow = window.standardWindowButton(.miniaturizeButton),
            let shortcut = NSApp.windowsMenu?.items.first(where: { $0.keyEquivalent == "m" }),
            shortcut.action == #selector(tuckAway)
          else { throw CocoaError(.fileReadUnknown) }
          print("status item", icon.window?.frame ?? .zero)
          yellow.performClick(nil)
          try await Task.sleep(nanoseconds: 250_000_000)
          guard !window.isVisible, !window.isMiniaturized, timer?.isValid == true else {
            throw CocoaError(.fileReadUnknown)
          }
          menu.performActionForItem(at: 0)
          try await Task.sleep(nanoseconds: 250_000_000)
          guard window.isVisible, !NSApp.isHidden else { throw CocoaError(.fileReadUnknown) }
          menu.performActionForItem(at: 1)
          guard !window.isVisible else { throw CocoaError(.fileReadUnknown) }
          menu.performActionForItem(at: 0)
          guard window.isVisible else { throw CocoaError(.fileReadUnknown) }
          print("PASS yellow, menu hide and restore, shortcut, background")
          window.performClose(nil)
          guard !window.isVisible, timer?.isValid == true else {
            throw CocoaError(.fileReadUnknown)
          }
          _ = applicationShouldHandleReopen(NSApp, hasVisibleWindows: false)
          print("reopened", window.isVisible, "dock", oldBadge)
          fflush(stdout)
          NSApp.terminate(nil)
        } catch {
          print("UI FAILURE", (error as NSError).userInfo)
          fflush(stdout)
          exit(1)
        }
      }
    }
  }
#endif
