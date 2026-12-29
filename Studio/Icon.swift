import AppKit

// Crop the centre of play for a distinct, legible Dock icon.
func dockIcon(_ game: Game) -> CGImage {
  let scene = SceneRenderer().image(time: 1, arrival: 1, boost: 0, sweep: 1, withTitle: false)
  let size = 108
  let crop = CGRect(x: 181, y: 6, width: size, height: size)
  let tile = scene.cropping(to: crop)!
  let ctx = CGContext(
    data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
    space: rgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  let rect = CGRect(x: 92, y: 92, width: 840, height: 840)
  let path = CGPath(roundedRect: rect, cornerWidth: 180, cornerHeight: 180, transform: nil)
  ctx.addPath(path)
  ctx.clip()
  ctx.interpolationQuality = .none
  ctx.draw(tile, in: rect)
  ctx.addPath(path)
  ctx.setLineWidth(28)
  ctx.setStrokeColor(hue(0x03081b, 0.65).cgColor)
  ctx.strokePath()
  return ctx.makeImage()!
}
