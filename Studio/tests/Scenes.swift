import Foundation

// Run without AppKit, game files, windows or access to the preferences domain.
@main
struct SceneChecks {
    static func main() {
        let background = Pixel()
        drawScenery(background)
        let a = Pixel()
        let b = Pixel()
        var last: [UInt32] = []
        var changes = 0
        for n in 0..<480 {
            let time = Double(n) / 30
            let arrival = min(1, time / 0.96)
            let boost = sin(Double.pi * min(1, Double(n % 60) / 10))
            for p in [a, b] {
                p.buffer = background.buffer
                drawAction(p, time, arrival, boost)
            }
            precondition(a.buffer.count == 320*114)
            precondition(a.buffer == b.buffer)
            precondition(a.buffer.allSatisfy { $0 >> 24 == 255 })
            if a.buffer != last { changes += 1 }
            last = a.buffer
        }
        precondition(changes > 30)
        precondition(Set(last).count >= 10)
        print("PASS 480 pairs of pixel frames, \(changes) distinct from predecessor, opaque and deterministic")
    }
}
