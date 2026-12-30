import AppKit
import Post

extension App: NSMenuDelegate {
  func menuNeedsUpdate(_ menu: NSMenu) {
    guard menu === statusItem.menu else { return }
    let summary = try? box.overview()
    menu.removeAllItems()
    let heading = NSMenuItem()
    heading.view = StatusHeader(summary)
    menu.addItem(heading)
    menu.addItem(.separator())

    func action(_ title: String, _ symbol: String, _ selector: Selector, _ key: String = "") {
      let item = menu.addItem(withTitle: title, action: selector, keyEquivalent: key)
      item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
      item.target = self
    }
    action("打开信箱", "macwindow", #selector(present), "o")
    if ready && !stopping {
      if summary?.canWrite == true {
        action("写信", "square.and.pencil", #selector(writeFromMenu))
      }
      if summary?.registered == true {
        action("全部信件", "tray.full", #selector(archiveFromMenu))
      }
    }
    menu.addItem(.separator())
    action("检查更新…", "arrow.triangle.2.circlepath", #selector(checkUpdates))
    if window.isVisible && !NSApp.isHidden {
      action("收起到菜单栏", "arrow.up.to.line", #selector(tuckAway), "m")
    }
    action("退出 Tegami", "power", #selector(NSApplication.terminate(_:)), "q")
    menu.items.last?.target = NSApp
  }

  @objc func writeFromMenu() { navigate(to: "write") }
  @objc func archiveFromMenu() { navigate(to: "history") }

  private func navigate(to destination: String) {
    present()
    guard ready, !stopping else { return }
    if box.needsRefresh { refresh() }
    web.callAsyncJavaScript(
      "await window.menuAction(destination)", arguments: ["destination": destination], in: nil,
      in: .page, completionHandler: nil)
  }
}

// Use the native menu for tracking, keyboard navigation, dark mode and dismissal.
// Only this non-interactive heading needs a custom view.
final class StatusHeader: NSView {
  override var isFlipped: Bool { true }

  init(_ summary: MailboxOverview?) {
    var title = "暂时无法读取信箱"
    var subtitle = "请打开信箱查看"
    var rows: [(String, String)] = []
    let hasNew = (summary?.unread ?? 0) > 0
    if let s = summary {
      if let stamp = s.incomingStamp {
        title = hasNew ? "\(s.unread) 封来信未拆" : "暂无新信"
        subtitle = (s.incomingCity ?? "日本") + "寄出　" + Self.shortStamp(stamp)
      } else {
        title = "Tegami"
        subtitle = s.registered ? "还没有收到第一封信" : "尚未登记通信地址"
      }
      if let stamp = s.sentStamp, let status = s.sentStatus {
        rows.append(("最近寄件", Self.shortStamp(stamp) + "　" + status))
      }
      var drafts = [String]()
      if s.newDrafts > 0 { drafts.append("新信 \(s.newDrafts) 封") }
      if s.replyDrafts > 0 { drafts.append("回信 \(s.replyDrafts) 封") }
      if !drafts.isEmpty { rows.append(("本机草稿", drafts.joined(separator: "　"))) }
    }

    super.init(frame: NSRect(x: 0, y: 0, width: 266, height: 64 + CGFloat(rows.count) * 24))
    let stamp = NSImageView(frame: NSRect(x: 13, y: 9, width: 46, height: 42))
    stamp.image = Self.postmark(unread: hasNew)
    stamp.contentTintColor =
      hasNew
      ? NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
          ? NSColor(srgbRed: 0.96, green: 0.58, blue: 0.48, alpha: 1)
          : NSColor(srgbRed: 0.69, green: 0.31, blue: 0.22, alpha: 1)
      } : .secondaryLabelColor
    addSubview(stamp)
    label(title, x: 70, y: 10, width: 182, font: .systemFont(ofSize: 14, weight: .medium))
    label(subtitle, x: 70, y: 32, width: 182, secondary: true)
    for (index, row) in rows.enumerated() {
      let y = 61 + CGFloat(index) * 24
      label(row.0, x: 16, y: y, width: 64, secondary: true)
      label(row.1, x: 80, y: y, width: 170, right: true)
    }
    setAccessibilityElement(true)
    setAccessibilityRole(.staticText)
    setAccessibilityLabel(([title, subtitle] + rows.map { $0 + " " + $1 }).joined(separator: "，"))
  }

  required init?(coder: NSCoder) { nil }

  private static func shortStamp(_ stamp: String) -> String {
    String(stamp.dropFirst(5)).replacingOccurrences(of: "-", with: "/")
  }

  private func label(
    _ text: String, x: CGFloat, y: CGFloat, width: CGFloat, font: NSFont = .systemFont(ofSize: 12),
    secondary: Bool = false, right: Bool = false
  ) {
    let field = NSTextField(labelWithString: text)
    field.frame = NSRect(x: x, y: y, width: width, height: 20)
    field.textColor = secondary ? .secondaryLabelColor : .labelColor
    field.font = font
    field.alignment = right ? .right : .left
    field.lineBreakMode = .byTruncatingTail
    addSubview(field)
  }

  private static func postmark(unread: Bool) -> NSImage {
    let image = NSImage(size: NSSize(width: 46, height: 42), flipped: false) { _ in
      NSColor.black.setStroke()
      let ring = NSBezierPath(ovalIn: NSRect(x: 7, y: 3, width: 36, height: 36))
      ring.lineWidth = 1.25
      ring.stroke()
      NSBezierPath(ovalIn: NSRect(x: 9.5, y: 5.5, width: 31, height: 31)).stroke()
      let waves = NSBezierPath()
      for y in [16, 20, 24] {
        waves.move(to: NSPoint(x: 0, y: y))
        waves.curve(
          to: NSPoint(x: 12, y: y + 3), controlPoint1: NSPoint(x: 4, y: y + 4),
          controlPoint2: NSPoint(x: 7, y: y))
      }
      waves.stroke()
      let symbol = unread ? "envelope.fill" : "envelope.open"
      NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
        .draw(in: NSRect(x: 15, y: unread ? 14 : 12, width: 20, height: unread ? 14 : 18))
      return true
    }
    image.isTemplate = true
    return image
  }
}
