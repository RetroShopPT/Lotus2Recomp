import Foundation

/// A fixed grid for palette-based art. All sprite positions use whole pixels.
final class Pixel {
  static let width = 320, height = 114
  var buffer = [UInt32](repeating: 0xff00_0000, count: Pixel.width * Pixel.height)

  @inline(__always) func dot(_ x: Int, _ y: Int, _ color: Int) {
    guard x >= 0, x < Pixel.width, y >= 0, y < Pixel.height else { return }
    buffer[y * Pixel.width + x] = 0xff00_0000 | UInt32(truncatingIfNeeded: color)
  }

  func rect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ color: Int) {
    let left = max(0, x)
    let top = max(0, y)
    let right = min(Pixel.width, x + w)
    let bottom = min(Pixel.height, y + h)
    guard left < right, top < bottom else { return }
    for row in top..<bottom {
      for col in left..<right { dot(col, row, color) }
    }
  }

  func line(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ color: Int) {
    var x = x0
    var y = y0
    let dx = abs(x1 - x0)
    let dy = -abs(y1 - y0)
    let sx = x0 < x1 ? 1 : -1
    let sy = y0 < y1 ? 1 : -1
    var error = dx + dy
    while true {
      dot(x, y, color)
      if x == x1 && y == y1 { break }
      let twice = 2 * error
      if twice >= dy {
        error += dy
        x += sx
      }
      if twice <= dx {
        error += dx
        y += sy
      }
    }
  }

  func oval(_ x: Int, _ y: Int, _ rx: Int, _ ry: Int, _ color: Int) {
    if ry <= 0 {
      rect(x - rx, y, 2 * rx + 1, 1, color)
      return
    }
    for offset in -ry...ry {
      let f = Double(offset) / Double(ry)
      let reach = Int((Double(rx) * sqrt(max(0, 1 - f * f))).rounded())
      rect(x - reach, y + offset, 2 * reach + 1, 1, color)
    }
  }

  func poly(_ pts: [Int], _ color: Int) {
    guard pts.count >= 6, pts.count % 2 == 0 else { return }
    let count = pts.count / 2
    let yy = (0..<count).map { pts[2 * $0 + 1] }
    let low = max(0, yy.min()!)
    let high = min(Pixel.height - 1, yy.max()!)
    guard low <= high else { return }
    var edges = [Int]()
    for y in low...high {
      edges.removeAll(keepingCapacity: true)
      for i in 0..<count {
        let j = (i + 1) % count
        if (yy[i] > y) != (yy[j] > y) {
          let step = Double(y - yy[i]) / Double(yy[j] - yy[i])
          edges.append(pts[2 * i] + Int((step * Double(pts[2 * j] - pts[2 * i])).rounded()))
        }
      }
      edges.sort()
      for k in stride(from: 1, to: edges.count, by: 2) {
        rect(edges[k - 1], y, edges[k] - edges[k - 1] + 1, 1, color)
      }
    }
    for i in 0..<count {
      let j = (i + 1) % count
      line(pts[2 * i], yy[i], pts[2 * j], yy[j], color)
    }
  }

  func sprite(_ x: Int, _ y: Int, _ rows: [String], _ colors: [Character: Int], _ scale: Int = 1) {
    for (j, row) in rows.enumerated() {
      for (i, code) in row.enumerated() {
        if let color = colors[code] {
          rect(x + i * scale, y + j * scale, scale, scale, color)
        }
      }
    }
  }
}
