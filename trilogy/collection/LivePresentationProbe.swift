// Compiled only by check-ark.sh. All mutations run on the main queue.
// Keep only field identities and timestamps for one bounded run.
import Foundation

final class LivePresentationProbe {
    private let generation: UInt64
    private var accepting = true
    private var closed = false
    private var received = 0
    private var images = Set<UInt64>()
    private var occluded = Set<UInt64>()
    private var emptyRun = 0
    private var longestEmpty = 0
    private var offered = Set<UInt64>()
    private var submitted = Set<UInt64>()
    private var presented = [UInt64: Double]()
    private var outstanding = Set<Int>()
    private var next = 0
    private var invalid = 0
    private var skipped = 0
    private var skippedWhileHidden = 0
    private var repeated = 0
    private var blended = 0

    init(generation: UInt64) { self.generation = generation }

    func receive(_ field: UInt64, hasImage: Bool, visible: Bool) {
        guard accepting else { return }
        received += 1
        if hasImage {
            images.insert(field)
            if !visible { occluded.insert(field) }
            emptyRun = 0
        } else {
            emptyRun += 1
            longestEmpty = max(longestEmpty, emptyRun)
        }
    }

    func offer(_ field: UInt64, generation token: UInt64) {
        if accepting && token == generation { offered.insert(field) }
    }

    // One callback per drawable. Multiple draws can share the same source
    // image. Count only the earliest valid presentation of that field.
    func submit(_ field: UInt64?, generation token: UInt64, synthetic: Bool) -> ((Double) -> Void)? {
        guard !closed, token == generation, let field = field, offered.contains(field) else { return nil }
        if synthetic { blended += 1; return nil }
        submitted.insert(field)
        next += 1
        let ticket = next
        outstanding.insert(ticket)
        return { [weak self] time in
            guard let self = self, !self.closed, self.outstanding.remove(ticket) != nil else { return }
            // Metal returns zero for an unpresented or skipped drawable.
            if time == 0 {
                self.skipped += 1
                if self.occluded.contains(field) { self.skippedWhileHidden += 1 }
                return
            }
            guard time.isFinite, time > 0 else { self.invalid += 1; return }
            if let prior = self.presented[field] {
                self.repeated += 1
                self.presented[field] = min(prior, time)
            } else {
                self.presented[field] = time
            }
        }
    }

    func finishOffers() { accepting = false }
    func close() { finishOffers(); closed = true }

    func report(hostFields: Int) throws {
        close()
        guard received == hostFields, images.count <= received, offered.isSubset(of: images),
              submitted.isSubset(of: offered),
              Set(presented.keys).isSubset(of: submitted),
              presented.count + repeated + skipped + invalid + outstanding.count == next else {
            throw CollectionError.protocolError("Inconsistent Metal sample")
        }
        let times = presented.values.sorted()
        var cadence = "fewer than two distinct times"
        if let first = times.first, let last = times.last, last > first {
            let gaps = zip(times.dropFirst(), times).map { ($0 - $1) * 1000 }.sorted()
            let p95 = gaps[(95 * gaps.count + 99) / 100 - 1]
            cadence = String(format: "valid span %.2f s, p95 %.2f ms, %d intervals over 30 ms",
                             last - first, p95, gaps.filter { $0 > 30 }.count)
        }
        let source = "\(images.count) with image, \(received - images.count) without, longest empty run \(longestEmpty)"
        print("PASS raster accounting: \(source), \(images.count - offered.count) unaccepted, \(occluded.count) images while occluded")
        let counts = "\(hostFields) host, \(offered.count) uploaded, \(submitted.count) submitted, \(times.count) presented"
        let callbacks = "\(repeated) redraws, \(blended) blends excluded, \(invalid) invalid, \(outstanding.count) pending"
        let zero = "\(skipped) zero timestamps (\(skippedWhileHidden) occluded at delivery)"
        print("PASS Metal sample accounting: \(counts), \(zero), \(callbacks), \(cadence)")
    }

    static func selfTest() {
        let p = LivePresentationProbe(generation: 2)
        for field: UInt64 in 1...6 {
            p.receive(field, hasImage: field <= 4, visible: field != 3)
            if field <= 4 { p.offer(field, generation: 2) }
        }
        p.offer(5, generation: 1)
        precondition(p.submit(5, generation: 2, synthetic: false) == nil)
        precondition(p.submit(1, generation: 1, synthetic: false) == nil)
        precondition(p.submit(1, generation: 2, synthetic: true) == nil)
        let first = p.submit(1, generation: 2, synthetic: false)!
        let late = p.submit(4, generation: 2, synthetic: false)!
        p.submit(1, generation: 2, synthetic: false)!(10.2)
        p.submit(3, generation: 2, synthetic: false)!(0)
        p.submit(3, generation: 2, synthetic: false)!(.nan)
        p.finishOffers()
        p.receive(7, hasImage: true, visible: true)
        p.offer(6, generation: 2)
        first(10.1)
        first(10.0)
        p.close()
        late(10.3)
        precondition(p.submit(4, generation: 2, synthetic: false) == nil)
        precondition(p.presented == [1: 10.1] && p.submitted == [1, 3, 4] && p.offered.count == 4)
        precondition(p.invalid == 1 && p.blended == 1 && p.repeated == 1 && p.outstanding.count == 1)
        precondition(p.skipped == 1 && p.skippedWhileHidden == 1 && p.received == 6)
        precondition(p.images == [1, 2, 3, 4] && p.longestEmpty == 2)
        print("PASS presentation accounting for stale, coalesced, reordered, duplicate, invalid and late callbacks")
    }
}
