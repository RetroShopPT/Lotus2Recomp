import AppKit

typealias F = CGFloat
func hue(_ code: Int, _ a: F = 1) -> NSColor {
  NSColor(
    srgbRed: F(code >> 16 & 255) / 255, green: F(code >> 8 & 255) / 255,
    blue: F(code & 255) / 255, alpha: a)
}
let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
func gradient(_ colors: [Int]) -> CGGradient {
  CGGradient(colorsSpace: rgb, colors: colors.map { hue($0).cgColor } as CFArray, locations: nil)!
}
func fill(_ c: CGContext, _ p: CGPath, _ colors: [Int]) {
  c.saveGState()
  let b = p.boundingBoxOfPath
  c.addPath(p)
  c.clip()
  c.drawLinearGradient(
    gradient(colors), start: CGPoint(x: 0, y: b.minY), end: CGPoint(x: 0, y: b.maxY), options: [])
  c.restoreGState()
}
func studioBox(_ c: CGContext, _ b: CGRect, _ r: F, _ color: Int, _ a: F = 1) {
  c.setFillColor(hue(color, a).cgColor)
  c.addPath(CGPath(roundedRect: b, cornerWidth: r, cornerHeight: r, transform: nil))
  c.fillPath()
}
struct Ink {
  let c: CGContext
  func box(_ x: F, _ y: F, _ w: F, _ h: F, _ k: Int, _ a: F = 1) {
    c.setFillColor(hue(k, a).cgColor)
    c.fill(CGRect(x: x, y: y, width: w, height: h))
  }
  func orb(_ x: F, _ y: F, _ r: F, _ colors: [Int]) {
    fill(
      c, CGPath(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2), transform: nil),
      colors)
  }
  func poly(_ pts: [F], _ k: Int, _ a: F = 1) {
    c.setFillColor(hue(k, a).cgColor)
    c.move(to: CGPoint(x: pts[0], y: pts[1]))
    for i in stride(from: 2, to: pts.count, by: 2) {
      c.addLine(to: CGPoint(x: pts[i], y: pts[i + 1]))
    }
    c.closePath()
    c.fillPath()
  }
}

func letters(
  _ text: String, _ size: F, _ weight: NSFont.Weight = .medium, mono: Bool = false,
  _ color: NSColor, _ x: F, _ y: F, _ spacing: F = 0
) {
  let font =
    mono
    ? NSFont.monospacedSystemFont(ofSize: size, weight: weight)
    : NSFont.systemFont(ofSize: size, weight: weight)
  (text as NSString).draw(
    at: CGPoint(x: x, y: y), withAttributes: [.font: font, .foregroundColor: color, .kern: spacing])
}

func still(_ scale: F, _ draw: (CGContext) -> Void) -> CGImage {
  let c = CGContext(
    data: nil, width: Int(960 * scale), height: Int(340 * scale), bitsPerComponent: 8,
    bytesPerRow: 0,
    space: rgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  c.translateBy(x: 0, y: 340 * scale)
  c.scaleBy(x: scale, y: -scale)
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: true)
  draw(c)
  NSGraphicsContext.restoreGraphicsState()
  return c.makeImage()!
}
