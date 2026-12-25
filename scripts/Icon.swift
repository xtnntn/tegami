import AppKit

let directory = URL(fileURLWithPath: CommandLine.arguments[1])
let icons = directory.appendingPathComponent("Tegami.iconset")
try FileManager.default.createDirectory(at: icons, withIntermediateDirectories: true)
func render(_ size: Int, _ file: URL, unread: Bool = false) throws {
  let bmp = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
    hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  let ctx = NSGraphicsContext(bitmapImageRep: bmp)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = ctx
  let ratio = CGFloat(size) / 1024
  ctx.cgContext.scaleBy(x: ratio, y: ratio)
  let ink = NSColor(srgbRed: 0.12, green: 0.22, blue: 0.24, alpha: 1)
  let cream = NSColor(srgbRed: 1, green: 0.98, blue: 0.93, alpha: 1)
  let seal = NSColor(srgbRed: 0.79, green: 0.28, blue: 0.18, alpha: 1)
  let tile = NSBezierPath(
    roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 184, yRadius: 184)
  let shadow = NSShadow()
  shadow.shadowColor = NSColor.black.withAlphaComponent(0.24)
  shadow.shadowOffset = NSSize(width: 0, height: -13)
  shadow.shadowBlurRadius = 24
  NSGraphicsContext.saveGraphicsState()
  shadow.set()
  ink.setFill()
  tile.fill()
  NSGraphicsContext.restoreGraphicsState()
  NSGradient(starting: ink.blended(withFraction: 0.14, of: .white)!, ending: ink)!.draw(
    in: tile, angle: -90)
  ctx.cgContext.translateBy(x: 512, y: 512)
  ctx.cgContext.rotate(by: 0.09)
  if unread {
    NSGraphicsContext.saveGraphicsState()
    ctx.cgContext.rotate(by: -0.25)
    seal.setFill()
    NSBezierPath(
      roundedRect: NSRect(x: -215, y: 26, width: 480, height: 287), xRadius: 15, yRadius: 15
    ).fill()
    NSGraphicsContext.restoreGraphicsState()
  }
  cream.setFill()
  NSBezierPath(
    roundedRect: NSRect(x: -294, y: -188, width: 588, height: 376), xRadius: 24, yRadius: 24
  ).fill()
  ink.setStroke()
  let line = NSBezierPath()
  line.lineWidth = 15
  line.lineJoinStyle = .round
  line.move(to: NSPoint(x: -294, y: 172))
  line.line(to: NSPoint(x: 0, y: -43))
  line.line(to: NSPoint(x: 294, y: 172))
  for sign: CGFloat in [-1, 1] {
    line.move(to: NSPoint(x: sign * 294, y: -176))
    line.line(to: NSPoint(x: sign * 82, y: 16))
  }
  line.stroke()
  (unread ? seal : ink).setFill()
  NSBezierPath(ovalIn: NSRect(x: -69, y: -103, width: 138, height: 138)).fill()
  cream.setStroke()
  let twig = NSBezierPath()
  twig.lineWidth = 7
  twig.lineCapStyle = .round
  twig.move(to: NSPoint(x: -27, y: -75))
  twig.line(to: NSPoint(x: 26, y: 6))
  twig.move(to: NSPoint(x: 0, y: -34))
  twig.line(to: NSPoint(x: -14, y: -9))
  twig.move(to: NSPoint(x: -8, y: -46))
  twig.line(to: NSPoint(x: 26, y: -42))
  twig.stroke()
  if unread {
    seal.setFill()
    let dot = NSBezierPath(ovalIn: NSRect(x: 151, y: 159, width: 182, height: 182))
    dot.fill()
    dot.lineWidth = 16
    dot.stroke()
  }
  NSGraphicsContext.restoreGraphicsState()
  try bmp.representation(using: .png, properties: [:])!.write(to: file)
}
for base in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    try render(
      base * scale,
      icons.appendingPathComponent("icon_\(base)x\(base)" + (scale == 2 ? "@2x" : "") + ".png"))
  }
}
try render(512, directory.appendingPathComponent("normal.png"))
try render(512, directory.appendingPathComponent("unread.png"), unread: true)
