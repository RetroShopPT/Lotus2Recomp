import AppKit

// Reframe the artwork for Finder so the whole silhouette survives at Dock size.
func dockIcon(_ game: Game) -> CGImage {
  let source = still(1024.0 / 340) { c in
    let box = CGRect(x: 26, y: 26, width: 288, height: 288)
    let path = CGPath(roundedRect: box, cornerWidth: 65, cornerHeight: 65, transform: nil)
    c.addPath(path)
    c.clip()
    c.saveGState()
    c.translateBy(x: -530, y: 0)
    backdrop(c, game.key)
    c.restoreGState()
    let scale: F = game.key == "sws" ? 1.02 : game.key == "cave" ? 0.63 : 0.59
    c.saveGState()
    c.translateBy(x: 170, y: 172)
    c.scaleBy(x: scale, y: scale)
    c.translateBy(x: game.key == "sws" ? -716 : -698, y: -168)
    animateArt(c, game, 0)
    c.restoreGState()
    c.addPath(path)
    c.setStrokeColor(hue(game.accent, 0.65).cgColor)
    c.setLineWidth(5)
    c.strokePath()
  }
  return source.cropping(to: CGRect(x: 0, y: 0, width: 1024, height: 1024))!
}
