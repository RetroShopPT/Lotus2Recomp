import CoreGraphics
import Foundation

// Host-only evidence for the scripted post-pause window. No feedback into the
// renderer, guest clock, quality governor or user defaults. All calls are on main.
struct DisplayQualification {
    // Only the muted, windowed, fixed D13 matrix. Keep other ARK commands
    // under their own allowlists and reject mixed modes or duplicate flags.
    static func accepts(_ arguments: [String]) -> Bool {
        let required: Set<String> = ["--display-evidence", "--realtime-display-test", "--ntsc-enhanced",
                                     "--no-smooth-motion", "--display-reuse", "--display-telemetry",
                                     "--display-filter=nearest"]
        let flags = arguments.filter { $0.hasPrefix("--") }
        let paths = arguments.filter { !$0.hasPrefix("--") }
        let options = Set(flags)
        return paths.count == 1 && !paths[0].isEmpty && options.count == flags.count &&
            options.isSuperset(of: required) && options.count == required.count + 2 &&
            options.intersection(["--fps=60", "--fps=120"]).count == 1 &&
            options.intersection(["--cpu-rc1", "--cpu-hybrid", "--cpu-musashi"]).count == 1
    }

    // Separate from the enhanced NTSC display matrix. Never enable Studio UI.
    static func acceptsPaula(_ arguments: [String]) -> Bool {
        let flags = Set(arguments.filter { $0.hasPrefix("--") })
        let paths = arguments.filter { !$0.hasPrefix("--") }
        let required: Set<String> = ["--paula-race-evidence", "--cpu-rc1", "--windowed",
                                     "--buffer=lowLatency", "--realtime-race-test"]
        guard paths.count == 1, !paths[0].isEmpty, arguments.count == required.count + 3,
              flags.count == required.count + 2, flags.isSuperset(of: required) else { return false }
        let extra = flags.subtracting(required)
        return extra == ["--studio-audio-smoke-test", "--ntsc-force"] ||
               extra == ["--spatial-audio-smoke-test", "--pal"] ||
               extra == ["--spatial-audio-smoke-test", "--ntsc-force"]
    }

    private var generation: UInt64?
    private var lastVisible: Bool?
    private var previousSubmissions = 0
    private(set) var changes = 0
    private(set) var resets = 0
    private(set) var hiddenSamples = 0
    private(set) var visibleDraws = 0
    private(set) var hiddenDraws = 0
    private(set) var focusedDraws = 0
    private(set) var screenChanges = 0
    private(set) var sizeChanged = false
    private var initialSize: (Int, Int)?
    private(set) var firstField: UInt64 = 0
    var started: Bool { generation != nil }

    mutating func begin(field: UInt64, pacing: DisplayD7Pacing) {
        self = Self()
        firstField = field
        generation = pacing.generation
        // The script calls begin immediately after resetMotion. Refuse a
        // partial generation if another host ever starts measuring later.
        previousSubmissions = pacing.submissions
        if pacing.submissions != 0 { resets += 1 }
    }

    mutating func screenChanged() {
        if started { screenChanges += 1 }
    }

    mutating func observe(visible: Bool, focused: Bool, width: Int, height: Int,
                          pacing: DisplayD7Pacing) {
        guard started else { return }
        if let previous = lastVisible, previous != visible { changes += 1 }
        lastVisible = visible
        if !visible { hiddenSamples += 1 }
        if let size = initialSize {
            if size != (width, height) { sizeChanged = true }
        } else {
            initialSize = (width, height)
        }
        if generation != pacing.generation || pacing.submissions < previousSubmissions {
            generation = pacing.generation
            previousSubmissions = 0
            resets += 1
        }
        // The host calls this after each encode as well as on AppKit events.
        // Timestamps stay in the renderer generation that owns the callback.
        let delta = pacing.submissions - previousSubmissions
        previousSubmissions = pacing.submissions
        if visible {
            visibleDraws += delta
            if focused { focusedDraws += delta }
        } else {
            hiddenDraws += delta
        }
    }

    func report(pacing: DisplayD7Pacing, field: UInt64) -> String {
        func ms(_ value: Double?) -> String {
            value.map { String(format: "%.3f", locale: Locale(identifier: "en_US_POSIX"), $0) } ?? "na"
        }
        let stable = started && firstField < field && lastVisible == true &&
            hiddenSamples == 0 && changes == 0 && resets == 0 && screenChanges == 0 &&
            !sizeChanged && (initialSize?.0 ?? 0) > 0 && (initialSize?.1 ?? 0) > 0 &&
            generation == pacing.generation && visibleDraws == pacing.submissions && visibleDraws > 0
        return [
            "D13_WINDOW start=\(firstField) end=\(field) stable=\(stable)",
            "visible=\(visibleDraws) hidden=\(hiddenDraws) focused=\(focusedDraws)",
            "hiddenSamples=\(hiddenSamples) changes=\(changes) resets=\(resets)",
            "screens=\(screenChanges) resized=\(sizeChanged)",
            "submitted=\(pacing.submissions) callbacks=\(pacing.callbacks)",
            "valid=\(pacing.validTimestamps) zero=\(pacing.dropped) invalid=\(pacing.invalid)",
            "unobserved=\(pacing.unobserved) intervals=\(pacing.intervalCount)",
            "coverageOK=\(pacing.sufficientCoverage) p50ms=\(ms(pacing.percentile(0.5))) p95ms=\(ms(pacing.percentile(0.95)))"
        ].joined(separator: " ")
    }
}

// Independent field clock. Never reset renderer state to start this measurement.
struct RaceProbe {
    private var invalid = 0, staleCount = 0
    private var lastReset: UInt64 = 0
    private var start: UInt64 = 0
    private var time = 0.0
    private var token: UInt64 = 0
    private var initial: CGSize?
    private var hidden = 0, samples = 0
    private var resized = false, changed = false
    var screenChanged = false
    var started: Bool { start > 0 }

    mutating func reset(field: UInt64, stale: Bool) {
        if stale { staleCount += 1 } else { invalid += 1 }
        lastReset = field
    }
    mutating func begin(field: UInt64, now: Double, generation: UInt64) {
        start = field
        time = now
        token = generation
    }
    mutating func observe(visible: Bool, size: CGSize, generation: UInt64) {
        guard started else { return }
        if initial == nil { initial = size }
        samples += 1
        if !visible { hidden += 1 }
        resized = resized || initial != size
        changed = changed || token != generation
    }
    func report(field: UInt64, now: Double) -> String {
        let span = field >= start ? field - start : 0
        let elapsed = now - time
        let hz = elapsed > 0 ? Double(span) / elapsed : 0
        let size = initial ?? .zero
        let stable = started && span == 600 && elapsed > 0 && samples >= 600 &&
            size.width > 0 && size.height > 0 && !resized && !changed &&
            !screenChanged && hidden == 0 && lastReset <= start
        return "RC7_SEGMENT invalid=\(invalid) stale=\(staleCount) lastReset=\(lastReset) " +
            "start=\(start) end=\(field) seconds=\(elapsed) hz=\(hz) samples=\(samples) " +
            "hidden=\(hidden) resized=\(resized) changed=\(changed) screen=\(screenChanged) stable=\(stable)"
    }
}
