import AppKit

func unit(_ value: F) -> F { min(1, max(0, value)) }
func ease(_ value: F) -> F {
  let v = 1 - unit(value)
  return 1 - v * v * v
}

private func bitmap(_ pixels: [UInt32], _ alpha: CGImageAlphaInfo, smooth: Bool) -> CGImage {
  // Double the source by nearest neighbour first. Linear sampling then
  // softens only the edges, keeping the centres of small sprites solid.
  let w = smooth ? Pixel.width * 2 : Pixel.width
  let h = smooth ? Pixel.height * 2 : Pixel.height
  let bytes: Data
  if smooth {
    var doubled = [UInt32](repeating: 0, count: w * h)
    for (i, pixel) in pixels.enumerated() {
      let j = (i / Pixel.width) * 2 * w + (i % Pixel.width) * 2
      doubled[j] = pixel
      doubled[j + 1] = pixel
      doubled[j + w] = pixel
      doubled[j + w + 1] = pixel
    }
    bytes = doubled.withUnsafeBytes { Data($0) }
  } else {
    bytes = pixels.withUnsafeBytes { Data($0) }
  }
  let info = CGBitmapInfo.byteOrder32Little.rawValue | alpha.rawValue
  return CGImage(
    width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32,
    bytesPerRow: w * 4, space: rgb, bitmapInfo: CGBitmapInfo(rawValue: info),
    provider: CGDataProvider(data: bytes as CFData)!, decode: nil, shouldInterpolate: smooth,
    intent: .defaultIntent)!
}

let bannerRect = CGRect(x: 0, y: 0, width: 960, height: 342)

final class SceneRenderer {
  private let title = Title()
  private let scene: [UInt32]
  private let shade: [UInt32]
  private let frame = Pixel()
  private var settledTitle: CGImage?

  init() {
    let p = Pixel()
    drawScenery(p)
    scene = p.buffer
    // Premultiplied transparent backing for the logo. The scene can now move
    // or change sampling without softening a single letter.
    var layer = [UInt32](repeating: 0, count: Pixel.width * Pixel.height)
    for y in 0..<Pixel.height {
      let slant = (57 - y) / 5
      for x in 0..<171 {
        let edge = x - slant + ((x + y) % 2 == 0 ? 2 : -2)
        if edge >= 161 { break }
        let base = UInt32(16 - max(3, (edge - 127) / 2))
        let a = (255 * base) >> 4
        let r = (7 * base) >> 4
        let g = (12 * base) >> 4
        layer[y * Pixel.width + x] = a << 24 | r << 16 | g << 8 | (2 * base)
      }
    }
    shade = layer
  }

  func image(time: Double, arrival: Double, boost: Double, smooth: Bool = false) -> CGImage {
    frame.buffer = scene
    drawAction(frame, time, arrival, boost)
    return bitmap(frame.buffer, .noneSkipFirst, smooth: smooth)
  }

  func logo(arrival: Double, sweep: Double) -> CGImage {
    let idle = arrival == 1 && sweep == 1
    if idle, let settledTitle { return settledTitle }
    frame.buffer = shade
    title.draw(frame, arrival, sweep)
    let image = bitmap(frame.buffer, .premultipliedFirst, smooth: false)
    if idle { settledTitle = image }
    return image
  }
}

extension Panel {
  var progress: F { paused ? 1 : unit((time - switched) / 0.34) }
  var cursor: F { from + (F(choice) - from) * ease(progress) }

  func drawBanner(_ c: CGContext) {
    let arrival = paused ? 1 : unit(time / 0.96)
    let sweep = progress < 1 ? progress : unit((arrival - 0.44) / 0.56)
    c.saveGState()
    c.clip(to: CGRect(x: 0, y: 60, width: 960, height: 340))
    c.translateBy(x: 0, y: 402)
    c.scaleBy(x: 1, y: -1)
    c.interpolationQuality = .none

    func paint(_ index: Int) {
      let preview = previews[index]
      let t = preview.frameTime(Double(time))
      let source = renderer.image(
        time: t, arrival: Double(arrival),
        boost: sin(Double(progress) * Double.pi), smooth: preview.smooth)
      c.saveGState()
      if preview.smooth { c.interpolationQuality = .low }
      preview.draw(c, source, t)
      c.restoreGState()
    }
    // Both sides of the wipe share a clock. Only the short transition needs
    // two scene draws. Pause and Reduce Motion switch in a single draw.
    if progress < 1 && previous != choice {
      paint(previous)
      let edge = floor(370 + 660 * (0.5 - 0.5 * cos(progress * .pi)))
      let path = CGMutablePath()
      path.addLines(between: [
        .zero, CGPoint(x: edge - 48, y: 0),
        CGPoint(x: edge + 48, y: 342), CGPoint(x: 0, y: 342),
      ])
      path.closeSubpath()
      c.saveGState()
      c.addPath(path)
      c.clip()
      paint(choice)
      c.restoreGState()
      c.setStrokeColor(hue(game.accent, 0.85 * sin(progress * .pi)).cgColor)
      c.setLineWidth(2)
      c.move(to: CGPoint(x: edge - 48, y: 0))
      c.addLine(to: CGPoint(x: edge + 48, y: 342))
      c.strokePath()
    } else {
      paint(choice)
    }
    c.draw(renderer.logo(arrival: Double(arrival), sweep: Double(sweep)), in: bannerRect)
    c.restoreGState()
    let ink = Ink(c: c)
    ink.box(0, 398, 960, 2, game.accent)
    if !sample {
      ink.box(39, 363, 16, 2, game.accent)
      letters(release, 12, .bold, mono: true, hue(0xf6f7ff), 66, 356, 0.65)
    }
  }
}
