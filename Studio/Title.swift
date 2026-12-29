import AppKit

// Each row uses the low seven bits. The same grid is used for glyphs and scenery.
private let face: [Character: [Int]] = [
  "A": [28, 62, 119, 99, 99, 127, 127, 99, 99],
  "C": [62, 127, 99, 96, 96, 96, 99, 127, 62],
  "E": [127, 127, 96, 96, 126, 96, 96, 127, 127],
  "I": [127, 127, 28, 28, 28, 28, 28, 127, 127],
  "M": [99, 119, 127, 127, 107, 99, 99, 99, 99],
  "R": [126, 127, 99, 99, 126, 124, 110, 103, 99],
  "J": [31, 31, 6, 6, 6, 6, 102, 126, 60],
  "G": [62, 127, 99, 96, 111, 103, 99, 127, 62],
  "Z": [127, 127, 7, 14, 28, 56, 112, 127, 127],

  "L": [96, 96, 96, 96, 96, 96, 96, 127, 127],
  "O": [62, 127, 99, 99, 99, 99, 99, 127, 62],
  "S": [62, 127, 99, 96, 62, 3, 99, 127, 62],
  "T": [127, 127, 28, 28, 28, 28, 28, 28, 28],
  "U": [99, 99, 99, 99, 99, 99, 99, 127, 62],
  "2": [62, 127, 99, 7, 30, 60, 112, 127, 127],
]

private let sun = [
  0xffffca, 0xffee6b, 0xffd948, 0xffc833, 0xffab1a, 0xff8c10, 0xff701b, 0xf34820, 0xce241a,
]
private let scarlet = [
  0xffe6a1, 0xffad45, 0xff6d22, 0xff4a18, 0xed251b, 0xd51a1a, 0xc10c21, 0x9a091f, 0x7d0c28,
]

struct Title {
  private var pixels = [UInt32](repeating: 0, count: Pixel.width * Pixel.height)
  private var ink: [(x: Int, y: Int, color: Int)] = []
  private let dark = 0x080e21

  init() {
    for x in 17...135 {
      for y in 60...77 where (x < 51 || x > 102) {
        let col = ((x + y / 4) / 6 + (y - 60) / 6) % 2 == 0 ? 0x101729 : 0xfcf7da
        mark(x, y, col)
      }
    }
    text("LOTUS", 78, 15, 3, 4, 4, sun, 4)
    text("2", 77, 55, 5, 4, 4, scarlet, 3)
    for (i, c) in pixels.enumerated() where c != 0 {
      ink.append((i % Pixel.width, i / Pixel.width, Int(c)))
    }
    pixels.removeAll(keepingCapacity: false)
  }

  private mutating func mark(_ x: Int, _ y: Int, _ c: Int) {
    guard x >= 0, x < Pixel.width, y >= 0, y < Pixel.height else { return }
    pixels[y * Pixel.width + x] = UInt32(c)
  }

  private mutating func text(
    _ s: String, _ cx: Int, _ top: Int, _ sx: Int, _ sy: Int, _ slope: Int, _ colors: [Int],
    _ depth: Int
  ) {
    let span = s.reduce(0) { $0 + ($1 == " " ? 3 : 8) } - 1
    var left = cx - (span * sx + 9 * sy / slope) / 2
    var mask = [Bool](repeating: false, count: pixels.count)
    var points = [(x: Int, y: Int)]()
    for letter in s {
      guard let bitmap = face[letter] else {
        precondition(letter == " ")
        left += 3 * sx
        continue
      }
      for y in 0..<(9 * sy) {
        for col in 0..<7 where bitmap[y / sy] & (64 >> col) != 0 {
          for dx in 0..<sx {
            let x = left + col * sx + dx + (9 * sy - y - 1) / slope
            let row = top + y
            precondition(x > 0 && x < Pixel.width - 1 && row > 0 && row < Pixel.height - 1)
            mask[row * Pixel.width + x] = true
            points.append((x, row))
          }
        }
      }
      left += 8 * sx
    }
    for (x, y) in points {
      for dy in -1...(depth + 1) {
        for dx in -1...1 { mark(x + dx - max(dy, 0) / 3, y + dy, dark) }
      }
    }
    for (x, y) in points {
      for d in 1...depth { mark(x - d / 3, y + d, d == depth ? dark : 0x43223f) }
    }
    for (x, y) in points {
      let i = y * Pixel.width + x
      let row = (y - top) / sy
      var c = colors[row]
      if !mask[i - Pixel.width] {
        c = 0xfffce4
      } else if !mask[i + Pixel.width] {
        c = colors[min(8, row + 2)]
      } else if !mask[i - 1] {
        c = colors[max(0, row - 2)]
      }
      mark(x, y, c)
    }
  }

  func draw(_ p: Pixel, _ u: Double, _ sweep: Double) {
    let dx = Int(65 * pow(1 - min(1, u * 1.6), 3))
    let shine = Int(220 * sweep) - 30
    for pt in ink {
      let highlight =
        sweep > 0 && sweep < 1 && abs(pt.x + pt.y / 4 - shine) < 2 && pt.color > 0x808080
      p.dot(pt.x - dx, pt.y, highlight ? 0xfffee1 : pt.color)
    }
  }
}

// The play key uses the same seven-column pixel alphabet as the title.
// NSButton still owns accessibility, keyboard focus and the Return shortcut.
func drawActionButton(
  _ c: CGContext, _ bounds: CGRect, _ word: String, _ symbol: String, _ accent: Int, _ lit: Bool
) {
  let d = Ink(c: c)
  let w = floor(bounds.width)
  let h = floor(bounds.height)
  let color = lit ? 0xf3ffef : accent
  c.setShouldAntialias(false)
  d.box(2, 8, w - 4, h - 16, color)
  d.box(5, 5, w - 10, h - 10, color)
  d.box(8, 2, w - 16, h - 4, color)
  d.box(8, 2, w - 16, 3, 0xffffff, 0.54)
  d.box(5, 5, 3, 3, 0xffffff, 0.54)
  d.box(2, 8, 3, h - 16, 0xffffff, 0.28)
  d.box(8, h - 7, w - 16, 5, 0x0b1630, 0.38)
  d.box(5, h - 10, w - 10, 3, 0x0b1630, 0.2)
  d.box(w - 5, 8, 3, h - 16, 0x0b1630, 0.3)
  let ink = 0x091224
  let size = word.count == 5 ? 3 : 2
  let width = (word.count * 8 - 1) * size
  let x = Int((w - F(width) - 34) / 2)
  let y = Int((h - F(9 * size)) / 2) - 2
  if symbol == "folder.fill" {
    d.box(F(x), h / 2 - 9, 8, 3, ink)
    d.box(F(x), h / 2 - 6, 20, 11, ink)
  } else {
    for n in 0...5 {
      d.box(F(x + n * 3), h / 2 - 14 + F(2 * n), 3, F(24 - 4 * n), ink)
    }
  }
  let bits = CGMutablePath()
  for (i, key) in word.enumerated() {
    guard let rows = face[key] else { continue }
    for (row, bitsInRow) in rows.enumerated() {
      for col in 0..<7 where bitsInRow & (64 >> col) != 0 {
        bits.addRect(
          CGRect(x: x + 34 + (i * 8 + col) * size, y: y + row * size, width: size, height: size))
      }
    }
  }
  c.setFillColor(hue(ink).cgColor)
  c.addPath(bits)
  c.fillPath()
  c.setShouldAntialias(true)
  glyph("return", 13, hue(ink, 0.69), CGRect(x: w - 38, y: -2, width: 20, height: h))
}
