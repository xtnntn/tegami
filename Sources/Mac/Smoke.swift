#if DEBUG
  import AppKit
  import WebKit
  extension App {
    private func completeParagraph() async throws {
      // Send Return and marked text only to this isolated test WebView.
      guard let client = window.firstResponder as? NSTextInputClient,
        let enter = NSEvent.keyEvent(
          with: .keyDown, location: .zero, modifierFlags: [],
          timestamp: ProcessInfo.processInfo.systemUptime,
          windowNumber: window.windowNumber, context: nil, characters: "\r",
          charactersIgnoringModifiers: "\r",
          isARepeat: false, keyCode: 36)
      else { throw CocoaError(.fileReadUnknown) }
      window.firstResponder?.keyDown(with: enter)
      try await Task.sleep(nanoseconds: 120_000_000)
      let current = NSRange(location: NSNotFound, length: 0)
      client.setMarkedText(
        "zhi", selectedRange: NSRange(location: 3, length: 0), replacementRange: current)
      try await Task.sleep(nanoseconds: 120_000_000)
      client.insertText("只好又用手机拍了一张。", replacementRange: current)
      try await Task.sleep(nanoseconds: 120_000_000)
      guard
        try await web.evaluateJavaScript(
          #"""
          (()=>{const f=$('draft');f.setSelectionRange(2,7,'backward');
          return f.value.endsWith('了。\n\n只好又用手机拍了一张。')&&window.composed===2})()
          """#) as? Bool == true
      else { throw CocoaError(.fileReadCorruptFile) }
      print("PASS native Return and marked text composition in WebKit")
    }

    private func checkParagraphs() async throws {
      // The computed text-indent is correct even when WebKit paints the wrong glyph positions.
      guard
        let sizes = try await web.evaluateJavaScript(
          """
          (()=>{const f=$('draft'),r=f.getBoundingClientRect(),s=getComputedStyle(f);
          return [r.x,r.y,parseFloat(s.fontSize),parseFloat(s.lineHeight)]})()
          """) as? [Double]
      else { throw CocoaError(.fileReadUnknown) }
      let em = sizes[2]
      let row = sizes[3]
      for (line, indent) in [(0, true), (1, true), (2, false), (4, true)] {
        let config = WKSnapshotConfiguration()
        config.rect = NSRect(
          x: sizes[0], y: sizes[1] + (Double(line) + 0.2) * row, width: 4.16 * em, height: row * 0.6
        )
        let strip = try await web.takeSnapshot(configuration: config)
        let image = NSBitmapImageRep(data: strip.tiffRepresentation!)!
        let first = (0..<image.pixelsWide).first { x in
          (0..<image.pixelsHigh).contains { y in
            (image.colorAt(x: x, y: y)?.usingColorSpace(.sRGB)?.brightnessComponent ?? 1) < 0.5
          }
        }
        let offset = 4.16 * Double(first ?? image.pixelsWide) / Double(image.pixelsWide)
        print("ink at line", line + 1, offset, "em")
        guard indent ? (1.9...2.6).contains(offset) : offset < 0.5 else {
          throw CocoaError(.fileReadCorruptFile)
        }
      }
      print("PASS measured paragraph and soft-wrap positions")
    }
    func smoke() {
      Task {
        do {
          let script = try String(
            contentsOf: root.appendingPathComponent("scenario.js"), encoding: .utf8)
          try await Task.sleep(nanoseconds: 800_000_000)
          let scenario = ProcessInfo.processInfo.environment["TEGAMI_SCENARIO"]
          if scenario == "origin" || scenario == "connection" {
            window.setContentSize(NSSize(width: 830, height: 562))
          }
          if scenario == "models" {
            guard let app = NSApp.mainMenu?.items.first?.submenu,
              let i = app.items.firstIndex(where: { $0.keyEquivalent == "," })
            else { throw CocoaError(.fileReadUnknown) }
            app.performActionForItem(at: i)
            try await Task.sleep(nanoseconds: 180_000_000)
          }
          let result: Any? = try await withCheckedThrowingContinuation { continuation in
            web.callAsyncJavaScript(script, arguments: [:], in: nil, in: .page) { result in
              continuation.resume(with: result)
            }
          }
          guard result != nil else { exit(1) }
          print("UI", result ?? "empty")
          if scenario == "writing" { try await completeParagraph() }
          try await Task.sleep(nanoseconds: 450_000_000)
          // Occluded WebKit windows may suspend a fade on its first frame. Capture the
          // settled view, keeping the ongoing mail route animation intact.
          _ = try await web.evaluateJavaScript(
            "for(const el of [$('inbox'),$('letter'),$('archive')]) for(const a of el.getAnimations()) a.finish()"
          )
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
          let summary = try box.overview()
          if scenario == "writing" { try await checkParagraphs() }
          if scenario == "transit" {
            // NSMenu.update() validates actions but doesn't simulate the user opening a menu.
            let closeMenu = Timer(timeInterval: 0.55, repeats: false) { _ in
              MainActor.assumeIsolated {
                guard let menu = self.statusItem.menu else { return }
                if let host = menu.items.first?.view?.window?.contentView {
                  print("native menu", host.bounds)
                  if let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
                    host.cacheDisplay(in: host.bounds, to: rep)
                    try? rep.representation(using: .png, properties: [:])?.write(
                      to: self.root.appendingPathComponent("native.png"))
                  }
                }
                menu.cancelTracking()
              }
            }
            RunLoop.main.add(closeMenu, forMode: .eventTracking)
            RunLoop.main.add(closeMenu, forMode: .default)
            icon.performClick(nil)
            closeMenu.invalidate()
          } else {
            menuNeedsUpdate(menu)
          }
          guard let header = menu.items.first?.view as? StatusHeader,
            (menu.item(withTitle: "写信") != nil) == summary.canWrite,
            (menu.item(withTitle: "全部信件") != nil) == summary.registered,
            menu.item(withTitle: "检查更新…")?.action == #selector(checkUpdates),
            menu.item(withTitle: "收起到菜单栏") != nil, menu.item(withTitle: "退出 Tegami") != nil
          else { throw CocoaError(.fileReadUnknown) }
          print("menu", header.accessibilityLabel() ?? "")
          @MainActor func select(_ title: String) throws {
            menuNeedsUpdate(menu)
            menu.update()
            let index = menu.indexOfItem(withTitle: title)
            guard index >= 0 else { throw CocoaError(.fileReadUnknown) }
            menu.performActionForItem(at: index)
          }
          yellow.performClick(nil)
          try await Task.sleep(nanoseconds: 250_000_000)
          guard !window.isVisible, !window.isMiniaturized, timer?.isValid == true else {
            throw CocoaError(.fileReadUnknown)
          }
          try select("打开信箱")
          guard menu.item(withTitle: "收起到菜单栏") == nil else { throw CocoaError(.fileReadUnknown) }
          try await Task.sleep(nanoseconds: 250_000_000)
          guard window.isVisible, !NSApp.isHidden else { throw CocoaError(.fileReadUnknown) }
          try select("收起到菜单栏")
          guard !window.isVisible else { throw CocoaError(.fileReadUnknown) }
          try select("打开信箱")
          guard window.isVisible else { throw CocoaError(.fileReadUnknown) }
          print("PASS yellow, menu hide and restore, shortcut, background")
          if scenario == "writing" {
            try select("全部信件")
            try await Task.sleep(nanoseconds: 250_000_000)
            guard
              try await web.evaluateJavaScript("view==='history'&&filter==='all'") as? Bool
                == true
            else { throw CocoaError(.fileReadUnknown) }
            try select("写信")
            try await Task.sleep(nanoseconds: 250_000_000)
            guard
              try await web.evaluateJavaScript("$('chooser').open&&$('sheets').children.length===2")
                as? Bool
                == true
            else { throw CocoaError(.fileReadUnknown) }
            print("PASS native archive and compose shortcuts while writing")
          }
          window.performClose(nil)
          guard !window.isVisible, timer?.isValid == true else {
            throw CocoaError(.fileReadUnknown)
          }
          _ = applicationShouldHandleReopen(NSApp, hasVisibleWindows: false)
          print("reopened", window.isVisible, "dock", oldBadge)
          fflush(stdout)
          NSApp.terminate(nil)
        } catch {
          print("UI FAILURE", error, (error as NSError).userInfo)
          fflush(stdout)
          exit(1)
        }
      }
    }
  }
#endif
