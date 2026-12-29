import AppKit
import CoreText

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
  func line(_ x: F, _ y: F, _ u: F, _ v: F, _ k: Int, _ w: F = 1, _ a: F = 1) {
    c.setLineWidth(w)
    c.setStrokeColor(hue(k, a).cgColor)
    c.move(to: CGPoint(x: x, y: y))
    c.addLine(to: CGPoint(x: u, y: v))
    c.strokePath()
  }
  func orb(_ x: F, _ y: F, _ r: F, _ colors: [Int]) {
    fill(
      c, CGPath(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2), transform: nil),
      colors)
  }
  func halo(_ x: F, _ y: F, _ radius: F, _ k: Int, _ a: F) {
    let g = CGGradient(
      colorsSpace: rgb, colors: [hue(k, a).cgColor, hue(k, 0).cgColor] as CFArray, locations: nil)!
    let center = CGPoint(x: x, y: y)
    c.drawRadialGradient(
      g, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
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
  func band(_ y: F, _ h: F, _ colors: [Int]) {
    fill(c, CGPath(rect: CGRect(x: 0, y: y, width: 960, height: h), transform: nil), colors)
  }
}

private struct Dice {
  var state: UInt64 = 9621
  mutating func next(_ max: F) -> F {
    state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
    return F(state >> 40) / 16_777_216 * max
  }
}

// Build the 12 pentagons and 20 hexagons by truncating an icosahedron.
func backdrop(_ c: CGContext) {
  var rng = Dice()
  let d = Ink(c: c)
  d.band(0, 340, [0x110d36, 0x462268, 0xe34970, 0x180e37])
  d.halo(650, 150, 360, 0xff6381, 0.21)
  for _ in 0..<(185) {
    let xx = rng.next(960)
    let yy = rng.next(172)
    let s = rng.next(1.8)
    d.box(xx, yy, s, s, 0xdffeff, 0.22 + rng.next(0.72))
    if s > 1.75 {
      d.line(xx - 4, yy, xx + 5, yy, 0xbce7ff, 0.7, 0.72)
      d.line(xx, yy - 5, xx, yy + 5, 0xbce7ff, 0.7, 0.7)
    }
  }
  let x: F = 710
  d.halo(x, 134, 247, 0xffaa4c, 0.8)
  d.orb(x, 138, 117, [0xfffee1, 0xffd058, 0xff5d3c, 0xff245e])
  for i in 0...12 {
    d.box(x - 119, 107 + F(i) * 10, 238, 1 + F(i) * 0.49, 0xb03268, 0.8)
  }
  for layer in 0..<2 {
    let k = [0x51244b, 0x231635][layer]
    var left: F = -12
    while left < 960 {
      let w = 18 + rng.next(34)
      let y = F(200 + layer * 26) - rng.next(96)
      d.box(left, y, w, 262 - y, k)
      if w > 41 {
        d.box(left + 6, y - 12, 5, 13, k)
        d.box(left + 7, y - 28, 2, 17, k)
      }
      for a in 0...3 {
        for j in 0...8 where rng.next(1) > 0.42 {
          d.box(
            left + F(a) * 5 + 3, y + 5 + F(j) * 7, 3, 2, j % 2 == 0 ? 0xff9a73 : 0x9b6cff, 0.58)
        }
      }
      left += w
    }
  }
  d.band(247, 93, [0x312443, 0x18152c, 0x090c20])
  for i in -10...10 { d.line(649, 246, 649 + F(i) * 184, 340, 0xf663cb, 1, 0.54) }
  for i in 0...8 { d.box(0, 247 + pow(F(i) / 8, 2) * 91, 960, 1.2, 0xe365b8, 0.55) }

  let fog = CGGradient(
    colorsSpace: rgb,
    colors: [hue(0x050817, 0.96).cgColor, hue(0x090c23, 0.68).cgColor, hue(0x0b0b21, 0).cgColor]
      as CFArray, locations: [0, 0.5, 1])!
  c.drawLinearGradient(fog, start: .zero, end: CGPoint(x: 618, y: 0), options: [])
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

// Shape the lettering once at artwork resolution, then apply the metal bands.
private func logo(_ c: CGContext, _ words: String, _ bounds: CGRect, _ accent: Int, _ top: Bool) {
  let f = CTFontCreateWithName("AvenirNext-Heavy" as CFString, 100, nil)
  let chars = Array(words.utf16)
  var glyphs = Array(repeating: CGGlyph(0), count: chars.count)
  CTFontGetGlyphsForCharacters(f, chars, &glyphs, chars.count)
  var widths = Array(repeating: CGSize.zero, count: chars.count)
  CTFontGetAdvancesForGlyphs(f, .horizontal, glyphs, &widths, glyphs.count)
  let path = CGMutablePath()
  var cursor: F = 0
  for (i, g) in glyphs.enumerated() {
    if let shape = CTFontCreatePathForGlyph(f, g, nil) {
      path.addPath(shape, transform: CGAffineTransform(translationX: cursor, y: 0))
    }
    cursor += widths[i].width - 2.1
  }
  let b = path.boundingBoxOfPath
  let shear: F = 0.21
  let sx = (bounds.width - bounds.height * shear) / b.width
  let sy = bounds.height / b.height
  var transform = CGAffineTransform(
    a: sx, b: 0, c: sy * shear, d: -sy, tx: bounds.minX - sx * b.minX, ty: bounds.maxY + sy * b.minY
  )
  guard let p = path.copy(using: &transform) else { return }
  c.saveGState()
  c.setLineJoin(.round)
  for i in [12, 7, 0] {
    c.saveGState()
    c.translateBy(x: -F(i) * 0.46, y: F(i))
    c.setFillColor(hue(i > 7 ? 0x070817 : 0x161b39).cgColor)
    c.setStrokeColor(hue(i == 7 ? 0x41385b : 0x06071a).cgColor)
    c.setLineWidth(7)
    c.addPath(p)
    c.drawPath(using: .fillStroke)
    c.restoreGState()
  }
  c.addPath(p)
  c.setLineWidth(2.4)
  c.setStrokeColor(hue(0xf6ffff).cgColor)
  c.strokePath()
  let colors =
    top
    ? [0xffffff, 0xadcce5, 0x5d84b4, 0xe1fcff, 0xffffff, 0x9ca6c8]
    : [0xffffed, accent, accent, 0x69638d]
  let grad = CGGradient(
    colorsSpace: rgb, colors: colors.map { hue($0).cgColor } as CFArray,
    locations: top ? [0, 0.42, 0.50, 0.52, 0.68, 1] : [0, 0.28, 0.81, 1])!
  c.addPath(p)
  c.clip()
  c.drawLinearGradient(
    grad, start: CGPoint(x: 0, y: bounds.minY), end: CGPoint(x: 0, y: bounds.maxY), options: [])
  c.restoreGState()
}

func plate(_ c: CGContext, _ g: Game) {

  let k = g.accent
  let d = Ink(c: c)
  for i in 0...2 {
    let v = F(i) * 10
    d.poly([46 + v, 45, 52 + v, 45, 58 + v, 32, 52 + v, 32], k, 1 - F(i) * 0.23)
  }
  let genre = "GRAND TOURING"
  letters(genre, 13, .bold, mono: true, hue(k), 84, 30, 2.1)
  logo(c, "LOTUS", CGRect(x: 45, y: 74, width: 401, height: 83), k, true)
  for i in 0...7 {
    let y = F(185 + 8 * i)
    let x = F(321 - 7 * i)
    d.poly([41, y, x, y, x - 5, y + 4, 41, y + 4], k, 0.88 - F(i) * 0.085)
  }
  logo(c, "2", CGRect(x: 263, y: 149, width: 155, height: 111), k, false)
  d.box(42, 294, 19, 2, k)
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

func layerImage(_ c: CGContext, _ frame: CGImage) {
  c.saveGState()
  c.translateBy(x: 0, y: 340)
  c.scaleBy(x: 1, y: -1)
  c.draw(frame, in: CGRect(x: 0, y: 0, width: 960, height: 340))
  c.restoreGState()
}

func animateArt(_ c: CGContext, _ game: Game, _ time: F, arrival: F = 1, boost: F = 0) {
  let ink = Ink(c: c)
  c.saveGState()
  c.clip(to: CGRect(x: 0, y: 0, width: 960, height: 340))
  for j in 0...29 {
    let k = F(j)
    let u = (k * 43 + time * (58 + F(j % 4) * 19)).truncatingRemainder(dividingBy: 520)
    let y = F((j * 97) % 326)
    ink.box(444 + u, y, 2 + F(j % 7), 2, game.accent, 0.38)
  }
  drawSubject(c, time, arrival, boost)
  for j in stride(from: 0, to: 340, by: 3) { ink.box(0, F(j), 960, 0.65, 0x040418, 0.21) }
  let i = (time * 170).truncatingRemainder(dividingBy: 1240) - 120
  ink.box(0, 338, 960, 2, game.accent, 0.83)
  ink.box(i, 338, 108, 2, 0xffffff, 0.95)
  c.restoreGState()
}
