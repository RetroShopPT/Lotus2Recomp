import AppKit

// The airframe is drawn in local longitudinal / lateral coordinates. Heights lift
// the armour plates, canopy and nacelles above the wing in the oblique projection.
func fighter(_ c: CGContext, _ t: CGFloat) {
  c.saveGState()
  defer { c.restoreGState() }
  let bounce = 2.4 * sin(t * 1.65)
  c.translateBy(x: 0, y: bounce)
  typealias V = (CGFloat, CGFloat)
  let ink = 0x080e28
  let black = 0x121831
  let dark = 0x263357
  let blue = 0x455b82
  let steel = 0x728cac
  let pale = 0xb9cfe0
  let white = 0xfff8e6
  let ice = 0xe7fcff
  let red = 0xeb322b
  let hot = 0xff6038
  let ruby = 0x9d1532
  let gold = 0xffba24
  let cream = 0xffed92
  let cyan = 0x49faff
  let teal = 0x008dbb
  func rgba(_ rgb: Int, _ a: CGFloat = 1) -> CGColor {
    CGColor(
      red: CGFloat(rgb >> 16) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
      blue: CGFloat(rgb & 255) / 255, alpha: a)
  }
  func point(_ u: CGFloat, _ v: CGFloat, _ z: CGFloat = 0) -> CGPoint {
    CGPoint(x: 490 + u - 0.41 * v, y: 92 + u * 0.34 + v * 0.72 - z)
  }
  func draw(_ col: Int, _ pts: [CGPoint], _ stroke: CGFloat = 0, _ opacity: CGFloat = 1) {
    c.beginPath()
    c.addLines(between: pts)
    c.closePath()
    c.setFillColor(rgba(col, opacity))
    if stroke > 0 {
      c.setStrokeColor(rgba(ink))
      c.setLineWidth(stroke)
      c.drawPath(using: .fillStroke)
    } else {
      c.fillPath()
    }
  }
  func plate(_ col: Int, _ height: CGFloat, _ pts: [V], _ border: CGFloat = 0) {
    draw(col, pts.map { point($0.0, $0.1, height) }, border)
  }
  func rect(_ col: Int, _ u: CGFloat, _ v: CGFloat, _ w: CGFloat, _ h: CGFloat, _ z: CGFloat) {
    plate(col, z, [(u, v), (u + w, v), (u + w, v + h), (u, v + h)])
  }
  func shine(_ u: CGFloat, _ v: CGFloat, _ z: CGFloat, _ radius: CGFloat, _ col: Int) {
    let q = point(u, v, z)
    let stops = [rgba(col, 0.84), rgba(col, 0.24), rgba(col, 0)] as CFArray
    if let g = CGGradient(
      colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: stops, locations: [0, 0.34, 1])
    {
      c.drawRadialGradient(
        g, startCenter: q, startRadius: 0, endCenter: q, endRadius: radius, options: [])
    }
  }
  c.setLineJoin(.round)
  // Pulsing, tapering ion plumes. Separate broad bloom and bright cores.
  func jet(_ u: CGFloat, _ v: CGFloat, _ z: CGFloat, _ length: CGFloat, _ scale: CGFloat) {
    let q = point(u, v, z)
    let width = 17 * scale
    let flicker = sin(t * 23 + v) * 0.05 + sin(t * 15 + v * 3) * 0.06
    let end = length * (1 + flicker)
    c.saveGState()
    c.translateBy(x: q.x, y: q.y)
    c.rotate(by: 0.328)
    func flame(_ col: Int, _ fraction: CGFloat, _ size: CGFloat, _ alpha: CGFloat) {
      let w = size * width
      let l = fraction * end
      let pts: [V] = [
        (-6, -w * 0.7), (9, -w), (l * 0.67, -w * 0.36), (l * 0.51, -w * 0.13),
        (l, 0), (l * 0.55, w * 0.2), (l * 0.8, w * 0.43), (12, w), (-6, w * 0.75),
      ]
      draw(col, pts.map { CGPoint(x: $0.0, y: $0.1) }, 0, alpha)
    }
    flame(0x2353ff, 1.04, 1.48, 0.23)
    flame(0x2075ff, 0.98, 1.12, 0.66)
    flame(0x00caff, 0.89, 0.81, 0.90)
    flame(cyan, 0.76, 0.6, 1)
    flame(ice, 0.64, 0.34, 1)
    for i in 0..<8 {
      let phase = (CGFloat(i) * 0.381 + t * 1.48).truncatingRemainder(dividingBy: 1)
      let x = 7 + (end - 18) * phase
      let y = CGFloat(i % 2 == 0 ? 1 : -1) * width * (0.32 + CGFloat(i % 4) * 0.25)
      c.setFillColor(rgba(ice, 0.88 * (1 - phase)))
      c.fill(CGRect(x: x, y: y, width: 5 + phase * 12, height: 1.55))
    }
    c.restoreGState()
  }
  jet(304, -40, 4, 106, 1)
  jet(304, 40, 4, 135, 1.1)

  // Swept outer panels, chevrons, recessed cooling vanes and cannon pods.
  func wing(_ s: CGFloat) {
    func w(_ col: Int, _ h: CGFloat, _ pts: [V], _ line: CGFloat = 0) {
      plate(col, h, pts.map { ($0.0, $0.1 * s) }, line)
    }
    let edge: [V] = [
      (74, 21), (107, 44), (167, 74), (209, 128), (246, 149),
      (271, 146), (257, 123), (267, 116), (246, 85), (268, 62), (265, 27),
    ]
    w(ink, -8, edge, 5)
    w(blue, -4, edge, 2)
    w(white, 0, edge, 2.4)
    w(pale, 0, [(83, 24), (147, 57), (229, 120), (265, 143), (247, 144), (206, 116), (174, 81)])
    w(
      steel, 0,
      [(232, 122), (212, 92), (199, 58), (265, 43), (265, 60), (246, 85), (266, 116), (257, 123)])
    w(dark, 0, [(195, 53), (250, 54), (237, 70), (242, 87), (229, 93)])
    w(black, 0, [(214, 65), (233, 68), (245, 95), (231, 91)], 2)
    for i in 0..<5 {
      let u = 218 + CGFloat(i) * 3.1
      let v = 68 + CGFloat(i) * 4.7
      w(steel, 0, [(u, v), (u + 11, v + 2), (u + 12, v + 4), (u + 1, v + 2)])
    }
    w(
      red, 1,
      [(132, 51), (167, 74), (209, 127), (246, 148), (267, 145), (246, 122), (198, 84), (173, 67)])
    w(hot, 1, [(154, 66), (167, 74), (213, 127), (241, 142), (210, 119)])
    w(ruby, 1, [(205, 97), (247, 124), (263, 143), (224, 117)])
    w(ink, 2, [(159, 62), (169, 67), (213, 111), (206, 107)])
    w(gold, 2, [(173, 69), (182, 75), (230, 115), (215, 106)])
    w(blue, 1, [(194, 59), (201, 63), (215, 80), (211, 81)])
    // High-contrast service marks near wing roots.
    for j in 0..<3 {
      let u: CGFloat = 168 + CGFloat(j) * 7
      w(ink, 2, [(u, 53), (u + 4, 55), (u + 12, 65), (u + 8, 63)])
    }
    // Outboard cannon, lower lip then pale upper carapace.
    let v: CGFloat = s < 0 ? 126 : 137
    func pod(_ col: Int, _ h: CGFloat, _ pts: [V], _ line: CGFloat = 0) {
      w(col, h, pts.map { ($0.0, $0.1 + v) }, line)
    }
    let start: CGFloat = s < 0 ? 161 : 119
    pod(ink, -3, [(start, -4), (211, -5), (229, 5), (start, 5)], 3)
    pod(steel, 2, [(start, -3), (211, -3), (208, 1), (start, 1)])
    pod(white, 4, [(start, -2), (199, -2), (200, 0), (start, 0)])
    for k in 0..<3 {
      let a = start + 5 + CGFloat(k) * 8
      pod(dark, 3, [(a, -5), (a + 4, -5), (a + 4, 5), (a, 5)])
    }
    let casePts: [V] = [
      (192, -6), (222, -11), (259, -11), (276, -5), (279, 7), (258, 13), (218, 12), (192, 6),
    ]
    pod(ink, -5, casePts, 4)
    pod(pale, 5, casePts, 2)
    pod(white, 6, [(193, -4), (224, -10), (252, -10), (238, -1), (196, 0)])
    pod(blue, 5, [(194, 4), (246, 2), (271, 0), (277, 6), (254, 12), (216, 10)])
    pod(red, 7, [(216, -9), (245, -11), (256, 0), (249, 9), (226, 8)])
    pod(hot, 8, [(216, -9), (242, -10), (224, -3)])
    pod(ink, 6, [(259, -8), (277, -4), (280, 7), (269, 10)])
    pod(cyan, 7, [(267, -3), (275, -1), (277, 5), (271, 6)])
    shine(272, s * v, 6, 9, cyan)
  }
  wing(-1)
  wing(1)

  // Centre hull, shaded underside and inset red nose stripe.
  let hull: [V] = [
    (0, 0), (74, -27), (128, -36), (204, -53), (276, -42),
    (301, -20), (301, 21), (259, 47), (188, 50), (88, 29), (26, 16),
  ]
  plate(ink, -9, hull, 5)
  plate(blue, -5, hull, 2)
  plate(pale, 4, hull, 2)
  plate(white, 5, [(1, 0), (76, -25), (145, -33), (197, -43), (158, -4), (40, 7)])
  plate(steel, 4, [(7, 2), (109, 13), (182, 28), (215, 43), (184, 47), (81, 26)])
  plate(blue, 5, [(18, 9), (93, 26), (145, 36), (96, 31), (26, 16)])
  plate(red, 7, [(3, 1), (90, -19), (151, -25), (122, 7), (73, 8), (33, 5)])
  plate(hot, 8, [(4, 1), (92, -18), (126, -17), (69, -5)])
  plate(ruby, 7, [(5, 1), (89, 1), (109, 6), (80, 10)])
  plate(gold, 8, [(19, 1), (66, -7), (79, -6), (64, -2)])
  plate(ink, 9, [(35, 11), (72, 16), (79, 21), (46, 15)])
  rect(cyan, 48, 13, 16, 2, 10)
  // Split engine housings and black heat shields.
  func motor(_ s: CGFloat) {
    func m(_ col: Int, _ h: CGFloat, _ pts: [V], _ line: CGFloat = 0) {
      plate(col, h, pts.map { ($0.0, $0.1 * s) }, line)
    }
    let body: [V] = [
      (143, 29), (169, 52), (221, 63), (261, 65), (292, 56), (307, 45), (302, 28), (253, 18),
      (195, 17),
    ]
    m(ink, -7, body, 4)
    m(dark, 1, body, 3)
    m(blue, 4, [(141, 28), (168, 51), (266, 58), (286, 44), (253, 29), (183, 23)])
    m(black, 7, [(235, 21), (289, 22), (304, 31), (311, 46), (294, 58), (248, 59)], 3)
    m(steel, 9, [(251, 24), (292, 29), (300, 33), (260, 35)])
    for i in 0..<4 {
      let a = 261 + CGFloat(i) * 8
      m(blue, 7, [(a, 26), (a + 4, 27), (a + 9, 43), (a + 5, 56), (a, 56), (a + 4, 43)])
      m(pale, 8, [(a, 27), (a + 4, 28), (a + 8, 35), (a + 4, 35)])
    }
    let cover: [V] = [
      (142, 26), (166, 44), (211, 56), (241, 57), (268, 47), (258, 28), (230, 15), (183, 16),
    ]
    m(ink, 8, cover, 4)
    m(red, 13, cover, 2)
    m(ruby, 13, [(144, 27), (171, 43), (213, 54), (242, 55), (266, 45), (207, 41)])
    m(hot, 15, [(146, 26), (178, 18), (216, 18), (245, 30), (196, 28)])
    m(white, 15, [(166, 24), (190, 18), (215, 18), (251, 30), (239, 32), (202, 26)])
    m(gold, 15, [(158, 29), (218, 36), (243, 48), (208, 42)])
    m(cream, 16, [(162, 29), (208, 35), (191, 35)])
    m(ink, 17, [(182, 31), (197, 32), (214, 39), (204, 39)])
    m(ink, 16, [(230, 35), (250, 37), (258, 46), (239, 43)])
    for j in 0..<3 {
      let x = 235 + CGFloat(j) * 5
      m(steel, 17, [(x, 37), (x + 2, 37), (x + 5, 42), (x + 3, 42)])
    }
    let q = point(303, 40 * s, 4)
    c.saveGState()
    c.translateBy(x: q.x, y: q.y)
    c.rotate(by: 0.22)
    for (size, col) in [(19, ink), (16, steel), (14, black), (11, teal), (8, cyan), (5, ice)] {
      let h = CGFloat(size)
      c.setFillColor(rgba(col))
      c.fillEllipse(in: CGRect(x: -h * 0.55, y: -h, width: h * 1.1, height: 2 * h))
    }
    c.restoreGState()
    shine(307, 40 * s, 4, 25, cyan)
  }
  motor(-1)
  // Intake and central dorsal spine.
  plate(
    black, 11,
    [
      (85, -9), (146, -31), (206, -24), (269, -18), (294, 0), (269, 19), (198, 25), (136, 25),
      (91, 14),
    ], 4)
  plate(
    steel, 14,
    [(119, -10), (146, -25), (207, -20), (250, -12), (277, 1), (259, 13), (209, 20), (140, 18)])
  plate(white, 19, [(120, -9), (185, -22), (245, -13), (279, 0), (232, 4), (178, 4)])
  plate(pale, 19, [(137, 2), (247, 4), (277, 0), (248, 13), (202, 18), (165, 17)])
  plate(ink, 21, [(177, -8), (206, -11), (239, -7), (254, 3), (211, 9), (177, 6)], 2)
  for k in 0..<6 {
    let u = 183 + CGFloat(k) * 9
    plate(blue, 22, [(u, -7), (u + 5, -7), (u + 12, 5), (u + 7, 5)])
    rect(steel, u, -7, 5, 2, 23)
  }
  // Raised rear stabiliser.
  draw(
    ink,
    [
      point(208, -4, 25), point(260, -5, 66), point(280, -4, 65), point(272, 4, 21),
      point(238, 6, 20),
    ], 3)
  draw(
    red,
    [
      point(211, -4, 25), point(261, -5, 64), point(277, -4, 64), point(269, 4, 27),
      point(242, 5, 24),
    ])
  draw(hot, [point(210, -4, 25), point(260, -5, 66), point(271, -4, 65), point(251, 1, 51)])
  draw(ruby, [point(227, 0, 25), point(271, 1, 48), point(269, 5, 24)])
  draw(gold, [point(238, 0, 34), point(270, 0, 54), point(268, 0, 46)])
  motor(1)
  // Armoured cockpit rim, coloured glazing and reflected horizon.
  let glass: [V] = [
    (75, 0), (101, -16), (138, -21), (164, -15), (182, -3), (174, 13), (145, 20), (109, 16),
    (88, 9),
  ]
  plate(ink, 10, glass, 4)
  plate(pale, 15, glass, 2)
  plate(
    black, 16,
    [(82, 0), (104, -14), (139, -18), (165, -12), (177, 1), (164, 13), (141, 16), (109, 13)], 2)
  plate(0x085e93, 18, [(85, 0), (106, -13), (133, -16), (147, -10), (158, 4), (137, 10), (111, 9)])
  plate(0x0faad8, 20, [(87, 0), (107, -10), (133, -14), (142, -8), (108, -1)])
  plate(cyan, 21, [(91, -2), (116, -12), (132, -13), (123, -8)])
  plate(ice, 22, [(107, -7), (118, -11), (127, -11), (119, -9)])
  plate(0x313474, 18, [(104, 6), (127, 4), (149, 2), (149, 9), (126, 12)])
  plate(ink, 20, [(132, -16), (139, -16), (155, -7), (161, 8), (154, 11), (149, -4)])
  plate(0x18bee4, 20, [(145, -14), (161, -10), (170, -3), (165, 3), (158, -5)])
  plate(white, 18, [(80, 3), (108, 13), (143, 17), (160, 15), (144, 21), (109, 17)])
  plate(blue, 17, [(134, 22), (172, 17), (184, 18), (157, 25)])
  for i in 0..<4 {
    let u: CGFloat = 92 + CGFloat(i) * 7
    plate(ink, 8, [(u, 20), (u + 4, 21), (u + 8, 27), (u + 4, 26)])
  }
  shine(116, -10, 21, 12, cyan)
  shine(19, 2, 5, 7, gold)
}
