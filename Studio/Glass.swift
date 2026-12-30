import AppKit

// Build once when settings change. Keep RGB slots on the display grid,
// independent of the scrolling image and the title overlay.
struct Glass {
  let image: CGImage
  init(_ rgbAt: (Int, Int) -> SIMD3<Int>) {
    let w = Int(bannerRect.width)
    let h = Int(bannerRect.height)
    var bytes = [UInt8](repeating: 255, count: w * h * 4)
    for y in 0..<h {
      for x in 0..<w {
        let c = rgbAt(x, y)
        for i in 0..<3 { bytes[(y * w + x) * 4 + i] = UInt8(clamping: c[i]) }
      }
    }
    let data = CGDataProvider(data: Data(bytes) as CFData)!
    image = CGImage(
      width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
      space: rgb, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
      provider: data, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
  }
  func apply(_ c: CGContext) {
    c.saveGState()
    c.interpolationQuality = .none
    c.setBlendMode(.multiply)
    c.draw(image, in: bannerRect)
    c.restoreGState()
  }
}
