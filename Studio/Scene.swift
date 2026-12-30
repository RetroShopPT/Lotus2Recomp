import Foundation

// A coastal hill climb. All distances are in the 320 × 114 native grid.
// Stationary layers share the blue of the ridge shadows with the car glass.
func drawScenery(_ p: Pixel) {
  let sky = [
    0x307ac8, 0x428dd7, 0x53a1e4, 0x6bb8ef, 0x83d3f0,
    0xa2e3f2, 0xc3ebed, 0xfff0ce,
  ]
  for (band, color) in sky.enumerated() {
    p.rect(0, band * 6, 320, 6, color)
  }
  func cloud(_ x: Int, _ y: Int) {
    p.poly(
      [
        x - 36, y, x - 12, y - 3, x - 10, y - 7, x - 6, y - 9, x - 3, y - 9,
        x, y - 7, x + 4, y - 8, x + 9, y - 4, x + 17, y - 5, x + 24, y - 1, x + 32, y,
      ],
      0xfffbe0)
    p.rect(x - 37, y, 70, 1, 0xd4f2f7)
    p.poly(
      [
        x - 11, y, x - 6, y - 3, x - 4, y - 7, x + 1, y - 4,
        x + 5, y - 5, x + 8, y - 2, x + 15, y - 3, x + 18, y,
      ], 0xd4f2f7)
    p.rect(x - 29, y + 2, 37, 1, 0xfffbe0)
    p.rect(x + 11, y + 2, 6, 1, 0xfffbe0)
  }
  cloud(60, 17)
  cloud(165, 15)
  cloud(199, 23)
  cloud(305, 12)
  p.rect(222, 8, 22, 1, 0xa2e3f2)
  p.rect(208, 10, 26, 1, 0xc3ebed)
  // Distant headland, snowcaps and sun-facing rock.
  p.poly(
    [
      0, 47, 0, 28, 94, 15, 174, 39, 183, 37, 193, 38, 207, 32, 215, 34,
      226, 26, 230, 26, 238, 18, 242, 20, 248, 15, 255, 19, 263, 9,
      276, 25, 283, 21, 308, 35, 319, 28, 319, 49,
    ], 0x769ccc)
  p.poly(
    [
      212, 36, 228, 26, 237, 18, 240, 20, 235, 20, 231, 28,
      226, 29, 222, 34,
    ], 0xc3ebed)
  p.poly([231, 32, 248, 15, 252, 18, 247, 17, 245, 21, 242, 22, 241, 26], 0xc3ebed)
  p.poly([249, 26, 263, 9, 272, 20, 264, 16, 262, 19, 261, 15, 257, 22], 0xfffbe0)
  p.poly(
    [
      196, 46, 238, 28, 231, 36, 258, 23, 254, 31, 275, 19,
      284, 28, 290, 24, 319, 34, 319, 50,
    ], 0x4165a3)
  p.poly(
    [
      212, 45, 237, 37, 251, 32, 248, 36, 274, 29, 278, 25, 296, 21,
      319, 17, 319, 52,
    ], 0x184d65)
  p.poly(
    [
      218, 46, 247, 36, 246, 39, 278, 30, 277, 34, 299, 25, 319, 23,
      319, 51,
    ], 0x187769)
  p.poly([238, 48, 271, 36, 267, 41, 303, 30, 319, 32, 319, 52], 0x339247)
  p.rect(0, 42, 211, 12, 0x307ac8)
  p.rect(0, 43, 207, 3, 0x53a1e4)
  for i in 0..<18 {
    p.rect(134 + i * 29 % 60, 43 + i * 7 % 8, 3 + i % 6, 1, i % 3 == 0 ? 0xfffbe0 : 0x83d3f0)
  }
  p.poly([162, 43, 169, 32, 169, 43], 0xfffbe0)
  p.poly([170, 35, 175, 43, 170, 43], 0xffc054)
  p.rect(163, 44, 12, 1, 0x184d65)
  p.poly([0, 53, 152, 53, 182, 48, 225, 44, 236, 45, 278, 39, 319, 41, 319, 114, 0, 114], 0x6bbb35)
  p.poly([0, 57, 193, 53, 171, 57, 223, 54, 271, 46, 310, 44, 319, 60, 319, 114, 0, 114], 0x339247)
  // Stone cottages with tile roofs beyond the bend.
  for (x, y, w) in [(219, 44, 7), (229, 43, 6), (237, 44, 9), (249, 42, 6)] {
    p.rect(x, y - 3, w, 4, 0xfff0ce)
    p.rect(x + w - 2, y - 2, 2, 3, 0x769ccc)
    p.rect(x - 1, y - 4, w + 2, 2, 0xd3482e)
    p.rect(x + 1, y - 5, w - 2, 1, 0xff9251)
    p.rect(x + 2, y - 2, 1, 2, 0x184d65)
  }
  func pine(_ x: Int, _ y: Int, _ r: Int) {
    p.oval(x + 3, y, r, 1, 0x184d65)
    p.rect(x - 1, y - r * 2, 3, r * 2, 0x16233b)
    p.line(x - 1, y - r, x - r / 2, y - r - r / 2, 0x16233b)
    p.line(x, y - r, x + r / 2, y - r - r / 2, 0x16233b)
    for (dx, dy, w) in [(-r / 2, 0, r / 2), (r / 2, 0, r / 2), (0, -r / 3, r * 3 / 4)] {
      let a = x + dx
      let b = y - r * 2 + dy
      p.oval(a, b, w, w / 2 + 1, 0x163951)
      p.oval(a - 1, b - 2, w, w / 2, 0x187769)
      p.oval(a - 2, b - 3, max(1, w - 2), w / 3, 0x339247)
      p.rect(a - w / 2 - 2, b - w / 3 - 3, max(2, w / 2), 1, 0xa7d841)
    }
  }
  pine(258, 48, 4)
  pine(279, 50, 7)
  pine(295, 51, 9)
  pine(312, 55, 17)
  pine(149, 57, 11)
}

// Original 101 × 51 pixel rear study of the early Esprit Turbo SE. Draw the
// fixed body once. The wheels, lighting and contact shadow follow the road.
private let esprit: [(Int, Int, Int)] = {
  let p = Pixel()
  p.buffer = Array(repeating: 0, count: Pixel.width * Pixel.height)
  let black = 0x080c1a
  let wine = 0x600f28
  let crimson = 0xad0d24
  let red = 0xe51624
  let vermilion = 0xff3d2c
  let coral = 0xff7654
  let sun = 0xffdfae
  func bar(_ x: Int, _ y: Int, _ width: Int, _ color: Int) { p.rect(x, y, width, 1, color) }
  // Slim roof, tapered buttresses and recessed rear glass.
  p.poly([4, 25, 10, 17, 24, 4, 30, 1, 41, 0, 60, 0, 72, 1, 78, 4, 91, 17, 96, 25], black)
  p.poly([6, 24, 25, 4, 32, 2, 45, 1, 60, 1, 71, 2, 77, 4, 94, 23], red)
  p.line(14, 15, 26, 4, coral)
  p.line(26, 4, 35, 2, sun)
  bar(36, 1, 23, coral)
  bar(33, 2, 36, vermilion)
  p.poly([29, 4, 71, 4, 78, 17, 22, 17], black)
  p.poly([31, 5, 69, 5, 72, 10, 28, 10], 0x203451)
  p.poly([31, 5, 56, 5, 46, 8, 29, 9], 0x4777a3)
  p.poly([32, 5, 43, 5, 36, 7, 30, 7], 0xa8e6ed)
  p.poly([62, 5, 68, 5, 70, 8, 57, 9], 0x33557e)
  bar(35, 10, 31, 0x141933)
  bar(28, 12, 44, 0x496582)
  bar(25, 14, 50, 0x233555)
  // Door mirrors and flared shoulders.
  for side in [-1, 1] {
    func stripe(_ x: Int, _ y: Int, _ w: Int, _ k: Int) {
      bar(side < 0 ? x : 101 - x - w, y, w, k)
    }
    for (j, w) in [7, 10, 10, 9, 5, 4].enumerated() {
      stripe(16 - w, 10 + j, w, black)
      if (1...3).contains(j) { stripe(17 - w, 10 + j, w - 2, [0, coral, red, crimson][j]) }
    }
    for j in 0..<12 {
      let x = 26 - j
      stripe(x, 4 + j, 3, side < 0 ? vermilion : crimson)
      stripe(x + 3, 4 + j, 1, side < 0 ? sun : coral)
    }
  }
  p.poly(
    [1, 26, 4, 20, 10, 17, 22, 17, 27, 19, 74, 19, 79, 17, 91, 17, 97, 20, 99, 26, 99, 37, 1, 37],
    black)
  p.poly(
    [2, 26, 5, 20, 10, 18, 18, 18, 26, 20, 75, 20, 82, 18, 91, 18, 96, 20, 98, 26, 98, 36, 2, 36],
    red)
  bar(9, 18, 10, coral)
  bar(4, 22, 93, vermilion)
  bar(7, 23, 63, coral)
  bar(8, 23, 18, sun)
  bar(5, 25, 91, crimson)
  // Raised wing. Leave daylight between the blade and the deck.
  for x in [24, 73] {
    p.rect(x, 16, 4, 6, wine)
    p.rect(x + 1, 17, 1, 4, coral)
    bar(x - 1, 21, 7, crimson)
  }
  p.poly([4, 17, 7, 14, 18, 13, 82, 13, 93, 14, 96, 17, 96, 20, 91, 17, 9, 17, 4, 20], wine)
  p.poly([5, 17, 8, 14, 92, 14, 95, 17, 90, 16, 10, 16], red)
  bar(10, 14, 81, coral)
  bar(12, 14, 43, sun)
  bar(22, 15, 61, vermilion)
  bar(34, 17, 34, black)
  // Black slatted rear panel, amber indicators and reversing lamps.
  p.rect(2, 26, 97, 10, black)
  for side in [-1, 1] {
    for j in 0...6 {
      let y = j + 27
      let x = side < 0 ? 3 : 77
      let order = [0xffae1e, 0xef2020, 0xd5e6f4, 0xe50f1f]
      for i in 0..<4 {
        let start = [0, 6, 12, 16][i]
        let w = [5, 5, 3, 5][i]
        let a = side < 0 ? x + start : x + 21 - start - w
        let color =
          j == 0
          ? [0xffde6b, coral, 0xffffff, coral][i]
          : j >= 5 ? [0x9e3f17, wine, 0x58638a, wine][i] : order[i]
        bar(a, y, w, color)
        if j == 2 || j == 3 {
          bar(a + 1, y, w - 2, i == 2 ? 0xffffff : i == 0 ? 0xffeb70 : 0xff7140)
        }
      }
      if j % 2 == 0 { bar(side < 0 ? 26 : 64, y, 11, 0x38435a) }
    }
  }
  // A UK-style plate lettered by hand in a 3 × 5 face.
  p.rect(39, 27, 23, 7, 0xffcb38)
  bar(39, 27, 23, 0xffeb79)
  for (i, rows) in [
    [4, 4, 4, 4, 7], [7, 5, 5, 5, 7], [7, 2, 2, 2, 2], [5, 5, 5, 5, 7], [7, 4, 7, 1, 7],
  ].enumerated() {
    for (r, mask) in rows.enumerated() {
      for b in 0..<3 where mask & (4 >> b) != 0 { p.dot(41 + i * 4 + b, 28 + r, black) }
    }
  }
  // Wraparound bumper, open lower valance and one polished tailpipe.
  p.poly([1, 34, 99, 34, 100, 36, 100, 40, 96, 44, 91, 47, 9, 47, 4, 44, 0, 40, 0, 36], black)
  p.poly([2, 35, 98, 35, 99, 37, 98, 41, 91, 46, 9, 46, 2, 41, 1, 37], crimson)
  p.rect(2, 36, 97, 4, red)
  bar(4, 36, 93, vermilion)
  bar(6, 36, 44, coral)
  bar(6, 36, 15, sun)
  bar(4, 40, 93, red)
  bar(8, 41, 84, 0xd60e28)
  bar(9, 42, 82, wine)
  for (x, w) in [(7, 15), (24, 53), (79, 15)] {
    p.rect(x, 43, w, 3, black)
    bar(x + 1, 43, w - 2, 0x1d1b32)
  }
  bar(16, 46, 64, red)
  p.oval(86, 45, 4, 3, 0x4c5873)
  p.oval(86, 45, 3, 2, 0xc5deed)
  p.rect(84, 44, 5, 3, black)
  bar(84, 43, 4, 0xffffff)
  return p.buffer.enumerated().compactMap { i, c in
    c == 0 ? nil : (i % Pixel.width - 50, i / Pixel.width - 51, Int(c))
  }
}()

private func roadCentre(_ z: Int) -> Double {
  let curve = [182, 185, 188, 192, 197, 203, 210, 217, 224, 230, 235, 239, 242, 244, 246, 247, 248]
  if z < curve.count { return Double(curve[z]) }
  let n = z - 16
  return 248 - Double(n * n) / 66
}

func drawAction(_ p: Pixel, _ t: Double, _ u: Double, _ boost: Double) {
  // Reciprocals keep the left and right rumble strips in phase with the centre line.
  let advance = t * 5 + boost * 0.9
  for z in 0...65 {
    let y = 48 + z
    let centre = roadCentre(z)
    let cx = Int(centre.rounded())
    let r = 3 + z * 2
    let n = max(1, z / 9)
    let range = 180.0 / Double(z + 2) + advance
    let band = Int(range)
    if z > 8 {
      let lawn = band % 2 == 0 ? 0x6bbb35 : 0x59ac36
      p.rect(0, y, 320, 1, lawn)
      let x = (z * 577 + 191) % 320
      p.rect(x, y, z / 3, 1, 0xa7d841)
    }
    let rumble = band % 2 == 0 ? 0xfffbe0 : 0xe52526
    p.rect(cx - r - n, y, 2 * (r + n), 1, rumble)
    p.rect(cx - r, y, 2 * r, 1, 0xfffbe0)
    let asphalt = band % 2 == 0 ? 0x59617a : 0x535b74
    let margin = max(1, z / 21)
    p.rect(cx - r + margin, y, 2 * (r - margin), 1, asphalt)
    if z > 5 {
      for side in [-1, 1] {
        p.rect(cx + side * r * 3 / 4, y, margin * 2, 1, 0x4c5369)
        p.rect(cx + side * r / 4, y, margin, 1, 0x4c5369)
      }
    }
    if z > 5 && band % 2 == 0 {
      for d in [-1, 1] {
        let at = centre + Double(d * r) / 3
        p.rect(Int(at.rounded()) - margin, y, margin * 2, 1, 0xfffbe0)
      }
    }
  }
  // Sunlit crash rail with short blue shadows on the inside of the bend.
  for z in 6...44 {
    let v = Int(roadCentre(z).rounded()) - z * 3 - 6
    let h = z / 6
    let y = z + 48
    p.rect(v - 4, y, 6, 1, 0x187769)
    p.rect(v - 4, y - h - 2, 6, 2, 0xfffbe0)
    p.rect(v - 4, y - h, 6, max(1, h / 2), 0x4165a3)
    if [8, 12, 16, 22, 32, 43].contains(z) {
      p.rect(v, y - h - 3, max(1, h / 2), h + 4, 0x16233b)
      p.rect(v - 1, y - h - 4, max(1, h / 2), h + 4, 0x769ccc)
      p.rect(v - 1, y - h - 4, max(1, h / 2), 2, 0xd3482e)
    }
  }
  // Reflective boards warn of the left turn.
  func arrow(_ x: Int, _ y: Int, _ scale: Int) {
    let s = scale
    p.rect(x - s, y - 7 * s, 2 * s, 7 * s, 0x16233b)
    p.rect(x - 5 * s, y - 12 * s, 10 * s, 8 * s, 0x10162e)
    p.rect(x - 5 * s + 1, y - 12 * s + 1, 10 * s - 2, 8 * s - 2, 0xffcf39)
    for v in -2...2 {
      p.rect(x + (abs(v) - 3) * s, y + (v - 8) * s, s * 4, s, 0x10162e)
    }
  }
  arrow(249, 53, 1)
  arrow(288, 57, 1)
  arrow(308, 68, 2)
  // Distant rivals at different positions in the turn.
  func rival(_ x: Int, _ y: Int, _ s: Int, _ paint: Int, _ light: Int) {
    let rows = [
      "....######....", "...#llllll#...", "..#l######p#..",
      ".#p#bbbbb##p#.", "##lppppppppp##", "#pppppppppppp#",
      "#rrr######rrr#", "#pppppllppppp#", "##############",
      ".##........##.",
    ]
    p.oval(x, y, s * 8, s, 0x222841)
    p.sprite(
      x - 7 * s, y - 10 * s, rows,
      [
        "#": 0x090d20, "l": light, "p": paint,
        "b": 0x4165a3, "r": 0xff4626,
      ], s)
  }
  rival(197, 51, 1, 0xffa423, 0xfffbe0)
  rival(277 + Int(2 * sin(t)), 69, 2, 0x2563cf, 0x83d3f0)

  // The car catches up to the camera. The suspension settles before the
  // horizon and lane markers return to their cruise pace.
  let x = 225 + Int(4 * sin(t * 1.6)) - Int(13 * boost)
  let y = 107 + Int(52 * pow(1 - u, 3)) - Int(3 * sin(u * Double.pi)) - Int(2 * boost)
  p.oval(x + 3, y - 1, 54, 6, 0x303047)
  p.oval(x, y, 46, 3, 0x13182c)
  for dx in [-42, 30] {
    p.rect(x + dx, y - 11, 13, 12, 0x080c1a)
    p.rect(x + dx + 1, y - 5, 2, 5, 0x1d233d)
  }
  for (dx, dy, color) in esprit { p.dot(x + dx, y + dy, color) }
  let glint = Int((t * 27).truncatingRemainder(dividingBy: 140))
  if glint < 68 { p.rect(x - 37 + glint, y - 37, 5, 1, 0xfffbe0) }
  if boost > 0.1 {
    p.oval(x + 36, y - 5, 3, Int(boost * 4), 0xff6720)
    p.oval(x + 36, y - 6, 2, Int(boost * 2), 0xfff9ac)
  }
}
