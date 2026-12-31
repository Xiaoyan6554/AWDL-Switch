import AppKit

let base = "Switch.iconset"
try FileManager.default.createDirectory(atPath: base, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let px = size * scale
    let rep = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
      hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = ctx
    let f = CGFloat(px) / 1024
    ctx.cgContext.scaleBy(x: f, y: f)
    let shape = NSBezierPath(
      roundedRect: NSRect(x: 88, y: 88, width: 848, height: 848), xRadius: 201, yRadius: 201)
    NSGradient(
      starting: NSColor(srgbRed: 0.03, green: 0.77, blue: 0.74, alpha: 1),
      ending: NSColor(srgbRed: 0.02, green: 0.22, blue: 0.46, alpha: 1))!.draw(
        in: shape, angle: -78)
    NSColor.white.set()
    let track = NSBezierPath(
      roundedRect: NSRect(x: 229, y: 251, width: 566, height: 267), xRadius: 134, yRadius: 134)
    track.fill()
    NSColor(srgbRed: 0.02, green: 0.44, blue: 0.56, alpha: 1).setFill()
    NSBezierPath(ovalIn: NSRect(x: 563, y: 286, width: 198, height: 198)).fill()
    NSColor.white.setStroke()
    for radius: CGFloat in [303, 445] {
      let wave = NSBezierPath()
      wave.appendArc(
        withCenter: NSPoint(x: 512, y: 327), radius: radius, startAngle: 51, endAngle: 129)
      wave.lineWidth = 68
      wave.lineCapStyle = .round
      wave.stroke()
    }
    ctx.flushGraphics()
    NSGraphicsContext.restoreGraphicsState()
    let suffix = scale == 1 ? "" : "@2x"
    let file = "\(base)/icon_\(size)x\(size)\(suffix).png"
    try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: file))
  }
}
