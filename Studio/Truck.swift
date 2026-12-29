import AppKit

// The body is painted back to front, with open arches over the suspension.
private struct DesertRacer {
  let c: CGContext
  let time: CGFloat

  private let ink = 0x100d22
  private let red = 0xd82724
  private let gold = 0xffc539
  private let ice = 0xfff9d5

  private func color(_ rgb: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
      red: CGFloat((rgb >> 16) & 255) / 255,
      green: CGFloat((rgb >> 8) & 255) / 255,
      blue: CGFloat(rgb & 255) / 255, alpha: alpha)
  }

  private func poly(_ rgb: Int, _ xy: [CGFloat]) {
    c.beginPath()
    c.move(to: CGPoint(x: xy[0], y: xy[1]))
    for i in stride(from: 2, to: xy.count, by: 2) {
      c.addLine(to: CGPoint(x: xy[i], y: xy[i + 1]))
    }
    c.closePath()
    c.setFillColor(color(rgb))
    c.fillPath()
  }

  private func rod(
    _ rgb: Int, _ w: CGFloat, _ x: CGFloat, _ y: CGFloat,
    _ tx: CGFloat, _ ty: CGFloat
  ) {
    c.setLineWidth(w)
    c.setStrokeColor(color(rgb))
    c.beginPath()
    c.move(to: CGPoint(x: x, y: y))
    c.addLine(to: CGPoint(x: tx, y: ty))
    c.strokePath()
  }

  private func disc(_ rgb: Int, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
    c.setFillColor(color(rgb))
    c.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
  }

  private func bloom(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
    if let g = CGGradient(
      colorsSpace: CGColorSpaceCreateDeviceRGB(),
      colors: [
        color(0xfffcd3, 0.94), color(0xffad43, 0.38),
        color(0xff6d10, 0),
      ] as CFArray,
      locations: [0, 0.29, 1])
    {
      let at = CGPoint(x: x, y: y)
      c.saveGState()
      c.setBlendMode(.screen)
      c.drawRadialGradient(
        g, startCenter: at, startRadius: 0,
        endCenter: at, endRadius: r, options: [])
      c.restoreGState()
    }
  }

  // Deep tread, recessed eight-spoke centers, bead locks and a lit outer lip.
  private func wheel(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, far: Bool = false) {
    c.saveGState()
    c.translateBy(x: x, y: y)
    c.scaleBy(x: s * 0.94, y: s)
    let angle = -time * 3.8 / s
    for offset in [-13, 0] {
      c.saveGState()
      c.translateBy(x: CGFloat(offset), y: CGFloat(offset) * 0.28)
      c.rotate(by: angle)
      disc(0x09091a, 0, 0, 54)
      for _ in 0..<24 {
        poly(0x0c0b1c, [-6, -52, -5, -58, 4, -58, 7, -52])
        poly(offset == 0 ? 0x35314a : 0x24203b, [-5, -57, 3, -57, 4, -54, -5, -54])
        c.rotate(by: .pi / 12)
      }
      c.restoreGState()
    }
    disc(0x28213c, 0, 0, 50)
    disc(0x0f0d20, 1, 2, 48)
    disc(0x20192e, 0, 0, 39)
    disc(0x080918, 0, 0, 35)
    if far {
      disc(0x3e2940, 0, 0, 25)
      disc(0x161125, 3, 1, 21)
      disc(0x513045, 3, 1, 8)
      c.restoreGState()
      return
    }
    disc(0xff7f28, 0, 0, 32)
    disc(0xffdf77, 0, -1, 30)
    disc(0xa3402b, -1, 0, 27)
    disc(0x241527, 1, 1, 25)
    c.saveGState()
    c.rotate(by: angle)
    for _ in 0..<8 {
      poly(0xbc4a2d, [-3, -7, -6, -24, 4, -24, 3, -7])
      poly(0xffb03a, [-3, -8, -5, -24, -1, -24, 0, -8])
      disc(0x962c27, 0, -29, 1.8)
      disc(ice, 5.7, -28.5, 1.3)
      poly(0x31273c, [-2, -47, 2, -47, 5, -44, -3, -44])
      c.rotate(by: .pi / 4)
    }
    disc(0x120e22, 0, 0, 14)
    disc(0xffd05c, 0, 0, 11)
    disc(0x8c3329, 0, 0, 8)
    disc(0x24172a, 0, 0, 5)
    for _ in 0..<6 {
      disc(ice, 0, -9.5, 1.2)
      c.rotate(by: .pi / 3)
    }
    c.restoreGState()
    c.restoreGState()
  }

  private func undercarriage() {
    wheel(55, 144, 0.86, far: true)
    wheel(299, 174, 0.76, far: true)
    poly(
      ink,
      [
        20, 115, 170, 72, 419, 128, 415, 180, 341, 186, 316, 203,
        219, 187, 129, 168, 61, 166, 12, 134,
      ])
    poly(0x3c2438, [206, 160, 332, 161, 303, 192, 228, 181])
    rod(0x79708b, 5, 221, 172, 312, 188)
    rod(0x3f354e, 4, 225, 177, 309, 193)
    rod(0x383145, 9, 32, 143, 156, 169)
    rod(0xb78a78, 3, 65, 147, 147, 161)
    for x: CGFloat in [108, 327] {
      let y: CGFloat = x < 200 ? 118 : 151
      rod(0x946178, 7, x, y, x - 10, y + 38)
      for i in 0..<5 {
        let b = CGFloat(i)
        rod(0xff5436, 3, x - 6 - b, y + b * 5, x + 5 - b, y + 4 + b * 5)
      }
    }
  }

  private func cockpit() {
    // Tubular rear cage.
    rod(ink, 11, 303, 39, 390, 112)
    rod(0xffb345, 3, 304, 36, 393, 110)
    rod(ink, 9, 355, 85, 319, 107)
    poly(ink, [113, 68, 173, 13, 188, 9, 269, 17, 308, 26, 337, 90, 283, 106])
    poly(gold, [121, 68, 180, 17, 268, 21, 304, 29, 332, 89, 262, 91])
    poly(ice, [175, 19, 186, 12, 267, 19, 300, 27, 261, 26])
    poly(ink, [131, 63, 180, 22, 260, 29, 222, 80])
    poly(0x275674, [141, 61, 182, 26, 251, 32, 219, 74])
    poly(0x4ab3c0, [148, 55, 182, 26, 251, 32, 243, 41, 206, 48])
    poly(0xb3ecdf, [178, 33, 184, 27, 250, 32, 244, 36])
    poly(0x14203d, [152, 59, 182, 51, 222, 54, 236, 45, 217, 73])
    poly(0x17142d, [230, 79, 267, 30, 302, 35, 321, 89])
    poly(0x31627c, [240, 77, 270, 35, 299, 40, 310, 71, 286, 51])
    poly(0x88dada, [269, 36, 298, 39, 301, 45, 266, 42])
    rod(0x815166, 3, 268, 42, 301, 82)
    rod(ink, 5, 292, 39, 292, 83)
    poly(ink, [234, 76, 230, 63, 247, 62, 253, 70, 248, 82])
    poly(0xb02a2b, [233, 66, 244, 65, 248, 72, 236, 72])
    // Roof-mounted driving lights.
    for i in 0..<4 {
      let x = 186 + CGFloat(i) * 20
      let y = 13 + CGFloat(i) * 2
      disc(ink, x, y, 10)
      disc(0xfea345, x, y, 6.7)
      disc(ice, x, y - 1, 5.3)
      rod(0xffffff, 1.8, x - 3, y - 2, x + 3, y - 2)
      bloom(x, y, 14)
    }
  }

  private func shell() {
    // Hood, front quarter, tall rear bedsides and opposing racing flashes.
    poly(
      ink,
      [
        6, 85, 16, 72, 131, 52, 229, 71, 330, 85, 418, 99,
        439, 109, 431, 170, 418, 179, 399, 156, 372, 140,
        343, 140, 324, 151, 308, 181, 218, 166, 206, 126,
        189, 109, 149, 98, 121, 110, 97, 148, 10, 129,
      ])
    poly(
      0xff8a1f,
      [
        14, 83, 21, 75, 131, 56, 228, 75, 344, 91, 433, 109,
        426, 166, 399, 142, 378, 131, 344, 132, 315, 148,
        303, 175, 221, 160, 212, 121, 186, 99, 153, 94,
        120, 104, 96, 135, 14, 122,
      ])
    poly(gold, [18, 79, 133, 57, 224, 75, 101, 102])
    poly(ice, [18, 79, 132, 56, 164, 61, 58, 80])
    poly(red, [47, 87, 161, 64, 183, 68, 70, 92])
    poly(0xff5820, [73, 92, 189, 69, 202, 72, 89, 96])
    poly(0xffe270, [101, 99, 220, 74, 339, 91, 429, 107, 425, 116, 214, 92, 167, 84])
    poly(ice, [103, 100, 207, 76, 222, 76, 168, 87, 117, 101])
    poly(
      red,
      [
        210, 105, 427, 129, 424, 157, 398, 137, 376, 129,
        340, 132, 314, 147, 302, 173, 223, 160, 216, 124,
      ])
    poly(0x891633, [222, 145, 308, 158, 301, 174, 223, 161])
    poly(0xffda55, [213, 103, 270, 107, 239, 145, 223, 140, 216, 120])
    poly(0xfff4c3, [258, 102, 315, 108, 274, 153, 222, 145])
    poly(0xff7223, [322, 109, 336, 111, 296, 155, 282, 153])
    poly(red, [266, 110, 294, 113, 270, 139, 257, 137, 274, 119, 259, 117])
    poly(0x381635, [219, 157, 306, 171, 301, 178, 221, 165])
    rod(0xe3542a, 2, 231, 94, 319, 103)
    rod(0x6c2c37, 2, 321, 100, 311, 147)
    rod(ink, 3.5, 298, 99, 310, 100)
    poly(0xfded99, [344, 104, 423, 115, 416, 121, 337, 111])
    poly(0xb72d24, [421, 126, 431, 126, 430, 144, 418, 142])
    poly(0xff7357, [423, 129, 429, 130, 427, 136, 421, 135])
    // Fenders.
    poly(
      0xffb12d,
      [
        99, 110, 117, 93, 154, 82, 202, 90, 225, 112,
        229, 152, 215, 145, 200, 117, 180, 105, 141, 103, 110, 124,
      ])
    poly(ice, [100, 109, 118, 92, 156, 81, 202, 89, 217, 103, 195, 96, 155, 89, 123, 98])
    poly(
      ink,
      [
        97, 137, 111, 110, 129, 98, 159, 93, 190, 100, 213, 123,
        222, 159, 206, 145, 188, 118, 144, 111, 114, 131,
      ])
    poly(
      0xffb438,
      [
        303, 167, 312, 137, 337, 119, 381, 122, 408, 138,
        423, 164, 406, 164, 374, 143, 343, 143, 319, 157,
      ])
    poly(0xffef99, [312, 138, 336, 118, 382, 120, 402, 134, 377, 127, 340, 125])
    poly(
      ink,
      [
        304, 177, 313, 146, 337, 130, 380, 131, 407, 149, 421, 173,
        408, 172, 381, 144, 340, 142, 317, 160, 313, 180,
      ])
  }

  private func nose() {
    poly(ink, [9, 82, 106, 102, 105, 138, 5, 119])
    poly(red, [13, 84, 105, 103, 103, 110, 10, 90])
    for i in 0..<4 {
      let y = CGFloat(96 + i * 5)
      rod(0x74617c, 2.2, 31, y, 73, y + 9)
    }
    poly(0x302339, [10, 92, 30, 95, 29, 113, 8, 110])
    poly(0xffba39, [12, 93, 28, 96, 26, 108, 10, 105])
    poly(ice, [13, 95, 26, 97, 24, 105, 11, 103])
    poly(0xe76124, [76, 106, 101, 111, 99, 128, 74, 123])
    poly(ice, [78, 108, 99, 112, 96, 124, 76, 120])
    poly(0xffffff, [79, 109, 97, 113, 95, 120, 77, 117])
    poly(ink, [2, 113, 104, 133, 100, 150, 21, 137, 1, 124])
    poly(0xa898a3, [4, 116, 102, 135, 98, 143, 5, 124])
    poly(0xffefc6, [5, 116, 100, 135, 96, 138, 7, 121])
    poly(0x3e2942, [35, 120, 66, 126, 63, 141, 33, 134])
    rod(0xf4843b, 3.5, 41, 126, 58, 130)
    bloom(18, 99, 26)
    bloom(87, 115, 32)
  }

  func draw() {
    c.saveGState()
    defer { c.restoreGState() }
    c.translateBy(x: 475, y: 45 + 1.8 * sin(time * 2.7))
    c.setLineCap(.butt)
    for i in 0..<28 {
      let p = (time * 0.58 + CGFloat(i) * 0.382).truncatingRemainder(dividingBy: 1)
      let x = 373 + p * 73
      let y = 207 + sin(CGFloat(i) * 2.1) * p * 35 + p * 8
      let w = 3 + CGFloat(i % 4) * 2
      c.setAlpha(1 - p * p)
      poly(i % 2 == 0 ? 0xf27a2d : 0xffc763, [x, y, x + w, y - 2, x + w - 1, y + 2, x + 1, y + 3])
    }
    c.setAlpha(1)
    undercarriage()
    cockpit()
    shell()
    nose()
    wheel(363, 192, 0.96)
    wheel(158, 162, 1.07)
  }
}

func truck(_ c: CGContext, _ t: CGFloat) {
  DesertRacer(c: c, time: t).draw()
}
