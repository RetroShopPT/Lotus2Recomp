import AppKit

// Night run. All coordinates are in the banner's flipped drawing space.
private struct CoupeArt {
  let c: CGContext
  let t: CGFloat

  func ink(_ rgb: Int, _ a: CGFloat = 1) -> CGColor {
    CGColor(
      red: CGFloat((rgb >> 16) & 255) / 255,
      green: CGFloat((rgb >> 8) & 255) / 255,
      blue: CGFloat(rgb & 255) / 255, alpha: a)
  }
  func shape(_ v: [CGFloat]) -> CGMutablePath {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: v[0], y: v[1]))
    for i in stride(from: 2, to: v.count, by: 2) {
      p.addLine(to: CGPoint(x: v[i], y: v[i + 1]))
    }
    p.closeSubpath()
    return p
  }
  func poly(_ col: Int, _ v: CGFloat...) {
    c.setFillColor(ink(col))
    c.addPath(shape(v))
    c.fillPath()
  }
  func oval(_ col: Int, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ a: CGFloat = 1) {
    c.setFillColor(ink(col, a))
    c.fillEllipse(in: CGRect(x: x - w, y: y - h, width: 2 * w, height: 2 * h))
  }
  func line(_ col: Int, _ width: CGFloat, _ x: CGFloat, _ y: CGFloat, _ x2: CGFloat, _ y2: CGFloat)
  {
    c.setStrokeColor(ink(col))
    c.setLineWidth(width)
    c.move(to: CGPoint(x: x, y: y))
    c.addLine(to: CGPoint(x: x2, y: y2))
    c.strokePath()
  }
  func wheel(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
    c.saveGState()
    c.translateBy(x: x, y: y)
    c.scaleBy(x: s, y: s)
    // The inside shoulder and the nearer, dished wheel face.
    oval(0x08061a, 18, -1, 33, 49)
    poly(0x0b081b, -5, -49, 21, -49, 22, 47, 0, 49)
    poly(0x211638, 21, 29, 39, 26, 34, 32, 15, 37)
    oval(0x090719, 0, 0, 34, 50)
    oval(0x211635, -2, -1, 31, 47)
    oval(0x100d24, 0, -1, 30, 44)
    oval(0x694895, -2, 0, 25, 39)
    oval(0xf19fc1, -3, -2, 24, 37)
    oval(0x392859, -2, -1, 23, 36)
    oval(0x0c0922, -4, 0, 21, 34)
    poly(0xffefd0, -22, -21, -17, -30, -7, -37, 3, -38, 11, -33, 1, -35, -10, -33, -17, -27)
    poly(0xa686f1, -23, 18, -15, 29, -5, 35, 3, 35, 10, 31, 5, 36, -5, 38, -17, 32)
    oval(0x362645, -4, 0, 16, 27)
    oval(0x16132b, -4, 0, 14, 24)
    c.saveGState()
    c.translateBy(x: -4, y: 0)
    c.scaleBy(x: 0.625, y: 1)
    c.rotate(by: -t * 4.6)
    for _ in 0..<7 {
      poly(0x613460, -4, -7, -4, -30, 0, -34, 7, -32, 7, -28, 3, -7)
      poly(0xe98e94, -6, -6, -6, -31, -2, -34, 4, -33, 0, -23, 0, -7)
      poly(0xffddb5, -6, -31, -2, -34, 4, -33, 2, -30, -5, -28)
      c.rotate(by: 2 * .pi / 7)
    }
    c.restoreGState()
    oval(0xb16c89, -4, 0, 9, 14)
    oval(0x291733, -5, 0, 7, 11)
    oval(0xf6a289, -5, 0, 4, 6)
    oval(0x130c20, -6, 0, 2.4, 4)
    c.restoreGState()
  }
  func draw() {
    c.saveGState()
    defer { c.restoreGState() }
    poly(0x24103c, 470, 246, 626, 233, 918, 248, 859, 278, 720, 308)
    poly(0x09071c, 500, 250, 687, 239, 904, 247, 846, 272, 737, 301)
    for i in 0..<6 {
      let y = CGFloat(241 + i * 11)
      let x = 746 + CGFloat(6 - i) * 16
      let d = (t * 170 + CGFloat(i * 31)).truncatingRemainder(dividingBy: 65)
      line(
        i % 2 == 0 ? 0xf73d84 : 0x883adb, i % 2 == 0 ? 2 : 1, x + d, y, min(x + d + 62, 932), y + 9)
    }
    c.translateBy(x: 0, y: 0.75 * sin(t * 9))
    // Wheels, floor pan, and underbody.
    oval(0x090619, 873, 231, 30, 35)
    poly(0x100b23, 474, 214, 532, 179, 746, 170, 917, 194, 906, 244, 877, 257, 767, 285, 484, 245)
    wheel(533, 231, 0.70)
    wheel(722, 252, 1)
    // Reserve the wheel openings when cutting the side panels.
    let side = shape([
      472, 217, 481, 197, 541, 174, 608, 122, 622, 115, 725, 106, 750, 111,
      841, 151, 904, 162, 919, 175, 918, 216, 909, 244, 771, 281, 479, 245,
    ])
    c.saveGState()
    c.addPath(side)
    c.clip()
    side.addEllipse(in: CGRect(x: 506, y: 191, width: 55, height: 81))
    side.addEllipse(in: CGRect(x: 682, y: 195, width: 81, height: 120))
    c.addPath(side)
    c.clip(using: .evenOdd)
    // Layered horizontal reflections make the slab sides read as curved.
    poly(0xe42138, 465, 99, 926, 99, 926, 285, 469, 285)
    poly(0xff5534, 472, 214, 481, 196, 546, 170, 646, 155, 769, 185, 782, 225, 465, 220)
    poly(0xff8a4c, 476, 199, 541, 173, 665, 167, 773, 185, 539, 185)
    poly(0xffdd85, 481, 197, 541, 174, 613, 170, 549, 178)
    poly(0xfc3024, 480, 206, 630, 178, 668, 177, 765, 190, 774, 227, 475, 221)
    poly(0xb50c40, 471, 221, 769, 223, 772, 284, 474, 248)
    poly(0x6a133e, 475, 228, 768, 240, 777, 283, 474, 246)
    poly(0xd62756, 477, 232, 691, 253, 771, 263, 772, 278, 479, 242)
    line(0xff9991, 2, 478, 240, 771, 274)
    line(0xff8278, 1.3, 559, 227, 647, 232)
    poly(0x951134, 583, 235, 590, 236, 600, 250, 592, 249)
    poly(0x951134, 593, 236, 600, 237, 610, 251, 602, 250)
    poly(0x951134, 603, 237, 610, 238, 620, 252, 612, 251)
    // Front corner and pop-up headlamp housings.
    poly(0xffd98a, 471, 208, 480, 199, 509, 192, 499, 201)
    poly(0x421034, 479, 210, 503, 205, 499, 216, 475, 219)
    poly(0xffbf4f, 480, 211, 500, 208, 498, 213, 477, 215)
    poly(0xffefac, 480, 211, 492, 209, 490, 212, 478, 214)
    poly(0x100e23, 475, 225, 498, 225, 500, 229, 475, 230)
    // Side door, recessed handle and high-flow side intake.
    poly(0xff492b, 564, 188, 648, 181, 653, 214, 565, 217)
    poly(0x99142e, 566, 216, 665, 208, 647, 219, 565, 220)
    line(0x9c1030, 1.3, 559, 187, 571, 253)
    line(0x86133a, 1.5, 647, 176, 653, 209)
    line(0x59122e, 1.5, 653, 209, 642, 260)
    poly(0x721231, 626, 188, 645, 187, 645, 193, 626, 194)
    poly(0x250e2b, 628, 189, 644, 188, 641, 191, 628, 192)
    poly(0xffb263, 627, 194, 642, 193, 640, 195, 628, 196)
    poly(0xf9573c, 574, 218, 663, 203, 684, 191, 668, 257, 639, 255, 648, 215)
    poly(0x5c0e35, 575, 219, 653, 208, 678, 197, 664, 252, 645, 250, 654, 213)
    poly(0x130b21, 652, 213, 673, 203, 662, 250, 646, 248)
    for i in 0..<4 {
      let u = CGFloat(i)
      line(0xbe2747, 1.5, 652 - u * 1.6, 220 + u * 7, 670 - u * 1.5, 216 + u * 8)
    }
    // Flared rear wheel arch and hot reflections.
    poly(0xff753d, 651, 199, 689, 173, 727, 178, 773, 195, 754, 201, 699, 188)
    poly(0xffbf61, 658, 194, 690, 172, 751, 183, 698, 180)
    poly(0xff412a, 676, 198, 710, 184, 772, 196, 787, 235, 757, 245)
    poly(0xffcd6c, 681, 216, 699, 195, 728, 191, 751, 200, 769, 230, 751, 210, 724, 198, 703, 200)
    poly(0xbd1548, 747, 199, 770, 217, 774, 249, 763, 257, 756, 216)
    // Roof and glass.
    poly(0xff723a, 537, 174, 606, 116, 733, 103, 781, 115, 847, 159, 693, 180)
    poly(0xffe691, 576, 153, 608, 118, 621, 113, 743, 104, 729, 110, 616, 120)
    poly(0xff4230, 609, 121, 636, 120, 751, 110, 735, 106)
    poly(0x190f29, 541, 176, 611, 122, 641, 121, 700, 174, 637, 171)
    poly(0x243b59, 551, 171, 613, 126, 637, 125, 680, 169, 626, 167)
    poly(0x36557b, 553, 171, 611, 127, 633, 125, 670, 137)
    poly(0x6ee5da, 554, 171, 611, 126, 635, 126, 601, 137)
    poly(0x476790, 562, 170, 595, 141, 610, 137, 577, 169)
    poly(0x0a122d, 579, 170, 614, 141, 629, 138, 645, 169)
    poly(0x82e0ec, 591, 151, 606, 138, 612, 137, 603, 144)
    poly(0x293764, 589, 166, 614, 150, 631, 146, 622, 153)
    poly(0x192139, 657, 166, 663, 157, 680, 169)
    poly(0x111126, 639, 120, 643, 121, 650, 171, 639, 174)
    poly(0x10102b, 639, 123, 748, 114, 837, 153, 702, 171)
    poly(0x304266, 648, 125, 745, 117, 820, 151, 705, 167)
    poly(0x526388, 651, 125, 746, 116, 760, 124, 659, 133)
    for i in 0..<6 {
      let k = CGFloat(i)
      line(0x0a0c29, 3.8, 660 + 9 * k, 132 + 6 * k, 757 + 12 * k, 122 + 5.4 * k)
      line(0x925578, 1.1, 659 + 9 * k, 130 + 6 * k, 756 + 12 * k, 120 + 5.4 * k)
    }
    poly(0xff6632, 638, 121, 649, 123, 712, 174, 692, 173)
    poly(0xffb448, 640, 122, 689, 163, 701, 177, 690, 171)
    line(0xffdb82, 2.5, 543, 176, 641, 171)
    line(0xff8b43, 2, 641, 171, 693, 174)
    // Rear deck.
    poly(0xff7034, 697, 173, 842, 150, 920, 171, 773, 198)
    poly(0xffb361, 710, 173, 837, 155, 894, 163, 765, 183)
    poly(0xf63527, 705, 177, 857, 157, 909, 164, 918, 174, 777, 194)
    poly(0xffdf83, 761, 191, 913, 167, 921, 172, 773, 197)
    // Rear fascia.
    poly(0x9d153d, 767, 195, 920, 170, 924, 224, 908, 249, 766, 285)
    poly(0x2d0b28, 771, 196, 918, 174, 916, 213, 774, 243)
    poly(0x0b0a1f, 775, 200, 915, 178, 912, 208, 778, 235)
    poly(0xff4a39, 772, 242, 918, 210, 917, 217, 776, 252)
    poly(0xf47968, 771, 242, 914, 211, 910, 215, 775, 246)
    poly(0x510c33, 773, 253, 913, 222, 911, 246, 773, 283)
    poly(0x15091f, 778, 258, 913, 229, 906, 246, 768, 281)
    // Narrow recessed plate holder, cooling grille, tail lamps.
    poly(0x260d28, 830, 214, 872, 207, 871, 228, 832, 236)
    poly(0x653750, 835, 218, 868, 211, 867, 224, 836, 231)
    poly(0xffcc79, 836, 219, 865, 213, 865, 223, 837, 229)
    for i in 0..<4 {
      let k = CGFloat(i)
      line(0x64213d, 1.2, 829, 194 + k * 4, 873, 187 + k * 4)
    }
    for i in 0..<2 {
      let a = i == 0 ? CGFloat(779) : 875
      let b = i == 0 ? CGFloat(824) : 913
      let y = i == 0 ? CGFloat(202) : 186
      let dy = i == 0 ? CGFloat(8) : 6
      c.saveGState()
      c.setShadow(offset: .zero, blur: 12, color: ink(0xff172c, 0.9))
      poly(0xd20b30, a, y, b, y - dy, b - 1, y - dy + 19, a + 2, y + 20)
      c.restoreGState()
      for row in 0..<2 {
        let v = y + CGFloat(row * 9)
        poly(0xff6a24, a + 1, v + 2, b - 2, v - dy + 2, b - 2, v - dy + 9, a + 2, v + 9)
        line(0xffed91, 2.6, a + 2, v + 4, b - 3, v - dy + 4)
      }
      line(0x99142a, 2, (a + b) / 2, y - 3, (a + b) / 2 + 1, y + 16)
    }
    for i in 0..<7 {
      let k = CGFloat(i)
      line(0x60244e, 2, 822 + k * 8, 250 - k * 1.8, 820 + k * 8, 265 - k * 1.9)
    }
    c.restoreGState()
    // Sill, exhaust tips and mirror.
    poly(0x180925, 560, 253, 681, 269, 682, 281, 557, 260)
    poly(0xff7c59, 562, 252, 682, 267, 682, 271, 561, 255)
    line(0xe6337a, 2, 565, 261, 678, 279)
    for i in 0..<2 {
      let x = CGFloat(787 + i * 15)
      oval(0xc38397, x, 268 - CGFloat(i * 3), 7.8, 6.8)
      oval(0x0e0a1c, x + 0.5, 267 - CGFloat(i * 3), 5.8, 4.7)
      oval(0x73304d, x, 268 - CGFloat(i * 3), 3.7, 2.1)
    }
    poly(0x221028, 562, 180, 570, 173, 558, 168, 550, 153, 581, 155, 581, 170, 575, 173, 574, 181)
    poly(0xff633b, 552, 154, 577, 154, 580, 164, 559, 165)
    poly(0xffce65, 551, 154, 577, 154, 577, 157, 554, 157)
    poly(0x54103a, 559, 165, 580, 164, 577, 170, 564, 169)
    // Split plane rear wing.
    poly(0x120b20, 750, 159, 764, 158, 782, 182, 759, 186)
    poly(0x120b20, 860, 146, 870, 145, 886, 164, 866, 167)
    poly(0x09091a, 705, 149, 883, 129, 902, 138, 904, 147, 735, 169, 705, 161)
    poly(0x372543, 705, 149, 884, 128, 902, 136, 728, 158)
    poly(0xf26b67, 705, 149, 882, 128, 890, 130, 716, 152)
    poly(0x552243, 730, 163, 899, 141, 895, 146, 735, 167)
    poly(0x120d23, 700, 146, 734, 154, 740, 174, 707, 167)
    poly(0x80405b, 700, 146, 733, 154, 733, 158, 702, 151)
    poly(0x16102c, 878, 126, 902, 132, 908, 149, 898, 149, 894, 138, 880, 135)
    line(0xfb995f, 1.8, 880, 127, 901, 132)
    let star = 0.53 + 0.47 * cos(t * 2.7)
    c.setAlpha(star)
    poly(0xfffee1, 609, 122, 616, 119, 618, 112, 619, 118, 633, 118, 620, 121, 619, 129, 617, 122)
    c.setAlpha(1)
    // Short neon trails.
    c.setBlendMode(.screen)
    for i in 0..<3 {
      let y = CGFloat(183 + i * 6)
      let d = CGFloat(7 * i) + 4 * sin(t * 4 + CGFloat(i))
      line(i == 0 ? 0xfe5217 : 0xf12a5c, 1.6, 902, y, 926 + d, y - 0.8)
    }
  }
}

func coupe(_ c: CGContext, _ t: CGFloat) {
  CoupeArt(c: c, t: t).draw()
}
