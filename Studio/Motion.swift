import AppKit

func unit(_ value: F) -> F { min(1, max(0, value)) }
func ease(_ value: F) -> F {
  let v = 1 - unit(value)
  return 1 - v * v * v
}

final class SceneRenderer {
  private let title = Title()
  private let scene: [UInt32]
  private let frame = Pixel()

  init() {
    let p = Pixel()
    drawScenery(p)
    scene = p.buffer
  }

  /// The title sits over a darkened crop of the scene. The ordered two-pixel
  /// pattern fades into the playfield without blurring the sprite artwork.
  private func shade() {
    for y in 0..<Pixel.height {
      let slant = (57 - y) / 5
      for x in 0..<171 {
        let edge = x - slant + ((x + y) % 2 == 0 ? 2 : -2)
        if edge >= 161 { break }
        let i = y * Pixel.width + x
        let color = frame.buffer[i]
        let amount = UInt32(max(3, (edge - 127) / 2))
        let base = 16 - amount
        let r = (((color >> 16) & 255) * amount + 7 * base) >> 4
        let g = (((color >> 8) & 255) * amount + 12 * base) >> 4
        let b = ((color & 255) * amount + 32 * base) >> 4
        frame.buffer[i] = 0xff00_0000 | r << 16 | g << 8 | b
      }
    }
  }

  func image(time: Double, arrival: Double, boost: Double, sweep: Double, withTitle: Bool = true)
    -> CGImage
  {
    frame.buffer = scene
    drawAction(frame, time, arrival, boost)
    if withTitle {
      shade()
      title.draw(frame, arrival, sweep)
    }
    let pixels = frame.buffer.withUnsafeBytes { Data($0) }
    let provider = CGDataProvider(data: pixels as CFData)!
    let info = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue
    return CGImage(
      width: Pixel.width, height: Pixel.height, bitsPerComponent: 8, bitsPerPixel: 32,
      bytesPerRow: Pixel.width * 4, space: rgb, bitmapInfo: CGBitmapInfo(rawValue: info),
      provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
  }
}

extension Panel {
  var progress: F { paused ? 1 : unit((time - switched) / 0.34) }
  var cursor: F { from + (F(choice) - from) * ease(progress) }
  func drawBanner(_ c: CGContext) {
    let arrival = paused ? 1 : unit(time / 0.96)
    let sweep = progress < 1 ? progress : unit((arrival - 0.44) / 0.56)
    let image = renderer.image(
      time: Double(time), arrival: Double(arrival),
      boost: sin(Double(progress) * Double.pi), sweep: Double(sweep))
    c.saveGState()
    c.clip(to: CGRect(x: 0, y: 60, width: 960, height: 340))
    c.interpolationQuality = .none
    c.translateBy(x: 0, y: 402)
    c.scaleBy(x: 1, y: -1)
    c.draw(image, in: CGRect(x: 0, y: 0, width: 960, height: 342))
    c.restoreGState()
    let ink = Ink(c: c)
    ink.box(0, 398, 960, 2, game.accent)
    if !sample {
      ink.box(39, 363, 16, 2, game.accent)
      letters(release, 12, .bold, mono: true, hue(0xf6f7ff), 66, 356, 0.65)
    }
  }
}
