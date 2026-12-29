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

// Half-sprite from the driver's side to the centre line, one cell per pixel.
// Keep glass vents, wing struts and marker clusters legible without filtering.
private let tailHalf = [
  ".........................##################",
  "......................###wwwwwwwwwwwwwwwwww",
  "....................##woooyyyyyyyyyyyyyyyyy",
  "...................#worrrrrrrrrrrrrrrrrrrrr",
  "..................#worr#########ddddddddddd",
  ".................#wor##ssssssssslllllllllll",
  "................#yor##slllllllleeeeeeeeeeee",
  "...............#yor##leeeeeeeeeeeeeeeeeeeee",
  "..............#yor##eeddddeeeeeeeeeeeeeeeee",
  ".............#yor##edddddddeeeeeeeeeeeeeeee",
  "...#######..#yor##ddddddddddddddddddddddddd",
  "..#wyoorr#.#yor##dddddddddddddddddddddddddd",
  "..#rrrrra##yorr##eeeeeeeeeeeeeeeeeeeeeeeeee",
  "...####a##yorr##ddddddddddddddddddddddddddd",
  "......###yorr##bbbbbbbbbbbbbbbbbbbbbbbbbbbb",
  "......#yooorr#ddddddddddddddddddddddddddddd",
  "....###orrrr###############################",
  "...#wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww",
  "..#yooooooooooooooooooooooooooooooooooooooo",
  "..#rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr",
  "..#aaarrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr",
  "...##########aaaa##########################",
  "....#rrraaab##aa##bbbbbbbbbbbbbbbbbbbbbbbbb",
  "...#yoorrrrrr####rrrrrrrrrrrrrrrrrrrrrrrrrr",
  "..#yoorrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr",
  "..#orr#####################################",
  ".#orr#yyyyy#ooooyyyy#ooooyyyy#ddddddddddddd",
  ".#orr#ooooo#yooooooo#yooooooo#d#d#d#d#d#d#d",
  ".#orr#orrrr#rrrrrrrr#rrrrrrrr#d#d#d#d#d#d#d",
  ".#rar#aaaar#rrraaaaa#rrraaaaa#bbbbbbbbbbbbb",
  ".#rar######################################",
  ".#aarrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr",
  ".#ayyyyyyyyyyyyyyyyyyyyyyyyyyyya###########",
  ".#arrrrrrrrrrrrrrrrrrrrrrrrrrrra#oyyyyyyyyy",
  ".#bbaaaaaaaaaaaaaaaaaaaaaaaaaaaa#oyyyyyyyyy",
  "..#bbbbbbbbbbbbbbbbbbbbbbbbbbbbb#oyyyyyyyyy",
  "..#########################################",
  "...#ddddddddd###ssssssssss##ddddddddddddddd",
  "...#ddddddddd##l##########l#d#d#d#d#d#d#d#d",
  "...#ddddddddd###eeeeeeeeee#################",
  "...#ddddddddd##############################",
  "...#bbbbbbbbb#.............................",
  "....#########..............................",
]
private let tail = tailHalf.map { $0 + String($0.reversed()) }
private let lacquers: [Character: Int] = [
  "#": 0x090d20, "d": 0x1f2546, "e": 0x345285, "l": 0x5d97d1, "s": 0xa2e3f2,
  "b": 0x421532, "a": 0x9b1434, "r": 0xe52526, "o": 0xff6129, "y": 0xffba57, "w": 0xfff0ce,
]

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
  rival(211, 55, 1, 0xffa423, 0xfffbe0)
  rival(264 + Int(2 * sin(t)), 69, 2, 0x2563cf, 0x83d3f0)

  // The car catches up to the camera. The suspension settles before the
  // horizon and lane markers return to their cruise pace.
  let x = 225 + Int(4 * sin(t * 1.6)) - Int(13 * boost)
  let y = 105 + Int(52 * pow(1 - u, 3)) - Int(3 * sin(u * Double.pi)) - Int(2 * boost)
  p.oval(x + 3, y - 3, 47, 5, 0x222841)
  p.rect(x - 36, y - 6, 75, 7, 0x10162e)
  p.sprite(x - 43, y - 42, tail, lacquers)
  // Hard glass reflections and a thin band across the lower hatch.
  p.line(x - 25, y - 33, x - 22, y - 36, 0xa2e3f2)
  p.line(x + 9, y - 32, x + 13, y - 36, 0x4165a3)
  p.line(x + 10, y - 32, x + 14, y - 36, 0x4165a3)
  p.line(x + 14, y - 33, x + 17, y - 36, 0x5d97d1)
  p.line(x - 26, y - 27, x + 25, y - 27, 0x345285)
  p.line(x - 20, y - 25, x + 38, y - 25, 0xffba57)
  p.line(x + 18, y - 25, x + 38, y - 25, 0xff6129)
  p.line(x - 24, y - 33, x - 21, y - 36, 0x5d97d1)
  for dx in [-6, -4, -1, 0, 3, 6] { p.rect(x + dx, y - 8, 1, 2, 0x421532) }
  if boost > 0.1 {
    for side in [-1, 1] {
      p.oval(x + side * 22, y - 2, 4, Int(boost * 4), 0xff6129)
      p.oval(x + side * 22, y - 3, 3, Int(boost * 2), 0xfffbe0)
    }
  }
}
