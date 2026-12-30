import AppKit

struct ProfilePreview {
  let smooth: Bool
  let glass: Glass?
  var detail: String? { nil }
  var rate: Double { smooth ? 60 : 24 }
  static func load(sample: Bool) -> [Self] {
    let domain = "com.retroshoppt.ultimatelotus2.progressive.configuration"
    let data =
      sample
      ? nil
      : UserDefaults.standard.persistentDomain(forName: domain)?["AmigaGameConfiguration.v1"]
        as? Data
    let settings =
      data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
    return profiles(settings)
  }
  private static func profiles(_ saved: [String: Any]) -> [Self] {
    func glass(_ mode: CRTMask, _ pitch: Int, _ strength: Float, _ compensate: Bool) -> Glass? {
      guard mode != .off && mode != .original && strength > 0 else { return nil }
      return Glass { x, y in
        let v = mode.modulation(
          x: x, y: y, pitch: pitch, strength: strength, compensation: compensate)
        return SIMD3<Int>(Int(255 * v.x), Int(255 * v.y), Int(255 * v.z))
      }
    }
    let mode = CRTMask(rawValue: saved["shadowMask"] as? Int ?? 0) ?? .original
    let pitch = CRTMask.pitch(saved["maskPitch"] as? Int ?? 0, scale: 3)
    let strength = (saved["maskStrength"] as? NSNumber)?.floatValue ?? 0.55
    let gain = saved["maskCompensation"] as? Bool ?? true
    return [
      Self(smooth: true, glass: glass(mode, pitch, strength, gain)),
      Self(smooth: false, glass: nil),
      Self(smooth: false, glass: glass(.slot, 1, 0.35, gain)),
    ]
  }
  func frameTime(_ t: Double) -> Double { t }
  func draw(_ c: CGContext, _ scene: CGImage, _ t: Double) {
    if smooth {
      // Gentle tracking camera with fractional placement. The launcher
      // illustrates motion, it does not measure the display refresh rate.
      let drift = sin(1.6 * t)
      c.draw(
        scene,
        in: CGRect(x: -47 - 7 * drift, y: -4 + 1.5 * sin(2.4 * t), width: 1024, height: 364.8))
    } else {
      c.draw(scene, in: bannerRect)
    }
    glass?.apply(c)
  }
  static func check() {
    let list = profiles(["shadowMask": 12, "maskPitch": 2, "maskStrength": 0.55])
    precondition(list[0].glass != nil && list[1].glass == nil && list[2].glass != nil)
    precondition(profiles(["shadowMask": 1])[0].glass == nil)
    precondition(list[0].rate > list[1].rate)
  }
}
