import Foundation
import CryptoKit
import Darwin

enum CollectionError: LocalizedError {
    case unavailable, invalidResource, protocolError(String), timeout, shutdownFailed, noSession
    var errorDescription: String? {
        switch self {
        case .unavailable: return "This game adapter has not been qualified."
        case .invalidResource: return "The selected file is not the supported reference edition."
        case .protocolError(let message): return message
        case .timeout: return "The worker did not respond within its time limit."
        case .shutdownFailed: return "The previous worker has not stopped; starting another game is blocked."
        case .noSession: return "No active reference session."
        }
    }
}

struct ResourceSpec {
    let size: Int
    let sha256: String
}

struct CatalogGame {
    let id: String
    let title: String
    let year: Int
    let note: String
    let spec: ResourceSpec?

    static let entries: [CatalogGame] = [
        .init(id: "lotus1", title: "Lotus Esprit Turbo Challenge", year: 1990,
              note: "Reference research — adapter pending", spec: nil),
        .init(id: "lotus2", title: "Lotus Turbo Challenge II", year: 1991,
              note: "Musashi reference diagnostic — experimental",
              spec: .init(size: 901120, sha256: "82dc1faf56823653cd3b0b299e179932c1fae117b03cae220e121d96ae8b3a06")),
        .init(id: "lotus3", title: "Lotus III: The Ultimate Challenge", year: 1992,
              note: "RECS reference research — adapter pending", spec: nil)
    ]
}

// Verified immutable-for-this-session private copy: the worker never receives
// the user's original path. No persistent save, network operation or asset log.
final class PreparedResource {
    let directory: URL
    let file: URL

    init(source: URL, spec: ResourceSpec) throws {
        guard source.isFileURL, spec.size > 0, spec.size <= 16 * 1024 * 1024 else {
            throw CollectionError.invalidResource
        }
        let info = try source.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        guard info.isRegularFile == true, info.fileSize == spec.size else {
            throw CollectionError.invalidResource
        }
        let handle = try FileHandle(forReadingFrom: source)
        defer { try? handle.close() }
        var bytes = Data()
        while bytes.count < spec.size + 1 {
            guard let part = try handle.read(upToCount: min(65536, spec.size + 1 - bytes.count)),
                  !part.isEmpty else { break }
            bytes.append(part)
        }
        guard bytes.count == spec.size,
              SHA256.hash(data: bytes).map({ String(format: "%02x", $0) }).joined() == spec.sha256
        else { throw CollectionError.invalidResource }
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("trilogy-session-" + UUID().uuidString)
        file = directory.appendingPathComponent("reference.adf")
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false,
                                                    attributes: [.posixPermissions: 0o700])
            try bytes.write(to: file)
            try FileManager.default.setAttributes([.posixPermissions: 0o400], ofItemAtPath: file.path)
        } catch {
            try? FileManager.default.removeItem(at: directory)
            throw error
        }
    }
    deinit { try? FileManager.default.removeItem(at: directory) }
}

struct GuestFrame {
    let result: Int
    let field: UInt64
    let steps: UInt64
    let cycles: UInt64
    let rgba: Data
    let pcm: Data
}

protocol GuestWorker: AnyObject {
    func start() throws
    func step(port1: Int, port2: Int, fields: Int) throws -> GuestFrame
    func shutdown() -> Bool
    func recover() -> Bool
}

extension GuestWorker {
    func recover() -> Bool { shutdown() }
}

// Called only on the supervisor's serial owner queue. Pipe operations are
// bounded; a malformed or stalled worker cannot be reused.
final class PipeGuestWorker: GuestWorker {
    private let process = Process()
    private let input = Pipe()
    private let output = Pipe()
    private let timeout: TimeInterval
    private var buffer = Data()
    private var closed = false
    private var usable = false
    private var previous: (UInt64, UInt64, UInt64) = (0, 0, 0)
    private var launched = false

    init(executable: URL, resource: PreparedResource, timing: String = "pal", timeout: TimeInterval = 5) throws {
        guard timing == "pal" || timing == "ntsc" else { throw CollectionError.invalidResource }
        self.timeout = timeout
        process.executableURL = executable
        process.arguments = ["--" + timing, resource.file.path]
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        // Suppress SIGPIPE on this writer only, not process-wide.
        guard fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1) != -1 else {
            throw CollectionError.protocolError("Unable to configure the worker pipe.")
        }
    }

    func start() throws {
        guard !launched && !closed else { throw CollectionError.protocolError("Worker already started.") }
        try process.run()
        launched = true
        guard try line() == "READY 1 320 200 48000" else {
            throw CollectionError.protocolError("Worker rejected the reference or protocol.")
        }
        usable = true
    }

    private func ready(_ fd: Int32, event: Int16, deadline: TimeInterval) throws {
        while true {
            let remaining = deadline - ProcessInfo.processInfo.systemUptime
            guard remaining > 0 else { throw CollectionError.timeout }
            var pfd = pollfd(fd: fd, events: event, revents: 0)
            let rc = poll(&pfd, 1, Int32(min(1000, max(1, ceil(remaining * 1000)))))
            if rc == 0 { continue }
            if rc < 0 && errno == EINTR { continue }
            guard rc > 0, (pfd.revents & Int16(POLLNVAL | POLLERR)) == 0,
                  (pfd.revents & Int16(event | Int16(POLLHUP))) != 0 else {
                throw CollectionError.protocolError("Worker pipe unavailable.")
            }
            return
        }
    }

    private func fill(deadline: TimeInterval) throws {
        let fd = output.fileHandleForReading.fileDescriptor
        while true {
            try ready(fd, event: Int16(POLLIN), deadline: deadline)
            var bytes = [UInt8](repeating: 0, count: 65536)
            let n = bytes.withUnsafeMutableBytes { Darwin.read(fd, $0.baseAddress, $0.count) }
            if n < 0 && errno == EINTR { continue }
            guard n > 0 else { throw CollectionError.protocolError("Unexpected worker EOF.") }
            buffer.append(contentsOf: bytes.prefix(n))
            return
        }
    }

    private func line() throws -> String {
        let deadline = ProcessInfo.processInfo.systemUptime + timeout
        while true {
            if let newline = buffer.firstIndex(of: 10) {
                let count = buffer.distance(from: buffer.startIndex, to: newline)
                guard count <= 127, let header = String(data: buffer.prefix(count), encoding: .ascii) else {
                    throw CollectionError.protocolError("Invalid worker header.")
                }
                buffer.removeFirst(count + 1)
                return header
            }
            guard buffer.count <= 127 else { throw CollectionError.protocolError("Worker header too long.") }
            try fill(deadline: deadline)
        }
    }

    private func payload(_ count: Int) throws -> Data {
        guard count >= 0, count <= 256000 else { throw CollectionError.protocolError("Invalid payload size.") }
        let deadline = ProcessInfo.processInfo.systemUptime + timeout
        while buffer.count < count { try fill(deadline: deadline) }
        let result = Data(buffer.prefix(count))
        buffer.removeFirst(count)
        return result
    }

    private func send(_ text: String) throws {
        guard let data = text.data(using: .ascii), data.count <= 128 else {
            throw CollectionError.protocolError("Invalid worker command.")
        }
        let fd = input.fileHandleForWriting.fileDescriptor
        let deadline = ProcessInfo.processInfo.systemUptime + timeout
        var offset = 0
        while offset < data.count {
            try ready(fd, event: Int16(POLLOUT), deadline: deadline)
            let n = data.withUnsafeBytes { bytes in
                Darwin.write(fd, bytes.baseAddress!.advanced(by: offset), bytes.count - offset)
            }
            if n < 0 && errno == EINTR { continue }
            guard n > 0 else { throw CollectionError.protocolError("Worker command failed.") }
            offset += n
        }
    }

    func step(port1: Int, port2: Int, fields: Int) throws -> GuestFrame {
        guard usable, (0...31).contains(port1), (0...31).contains(port2),
              (1...8).contains(fields) else { throw CollectionError.protocolError("Invalid step.") }
        do {
            try send("STEP \(port1) \(port2) \(fields)\n")
            let parts = try line().split(separator: " ")
            guard parts.count == 7, parts[0] == "FRAME",
                  let rc = Int(parts[1]), rc == 0 || rc == 1,
                  let field = UInt64(parts[2]), let steps = UInt64(parts[3]), let cycles = UInt64(parts[4]),
                  let rgba = Int(parts[5]), rgba == 0 || rgba == 256000,
                  let pcm = Int(parts[6]), (0...16384).contains(pcm),
                  field >= previous.0, steps >= previous.1, cycles >= previous.2,
                  field - previous.0 <= UInt64(fields) else {
                throw CollectionError.protocolError("Invalid worker frame metadata.")
            }
            let image = try payload(rgba)
            let audio = try payload(pcm * 4)
            previous = (field, steps, cycles)
            return GuestFrame(result: rc, field: field, steps: steps, cycles: cycles, rgba: image, pcm: audio)
        } catch {
            usable = false
            throw error
        }
    }

    private func waitForExit(_ seconds: TimeInterval) -> Bool {
        let end = ProcessInfo.processInfo.systemUptime + seconds
        while process.isRunning && ProcessInfo.processInfo.systemUptime < end { usleep(10000) }
        return !process.isRunning
    }

    private func closePipes() {
        try? input.fileHandleForWriting.close()
        try? output.fileHandleForReading.close()
        buffer.removeAll()
        closed = true; usable = false
    }

    func shutdown() -> Bool {
        if closed { return true }
        if !launched { closePipes(); return true }
        guard usable, process.isRunning, buffer.isEmpty else { return false }
        do {
            try send("QUIT\n")
            guard try line() == "BYE", waitForExit(timeout),
                  process.terminationReason == .exit, process.terminationStatus == 0,
                  buffer.isEmpty else { usable = false; return false }
            let fd = output.fileHandleForReading.fileDescriptor
            try ready(fd, event: Int16(POLLIN), deadline: ProcessInfo.processInfo.systemUptime + timeout)
            var trailing: UInt8 = 0
            guard Darwin.read(fd, &trailing, 1) == 0 else { usable = false; return false }
            closePipes()
            return true
        } catch { usable = false; return false }
    }

    func recover() -> Bool {
        if closed { return true }
        usable = false
        if launched, process.isRunning {
            process.terminate()
            if !waitForExit(0.3) {
                if process.isRunning { Darwin.kill(process.processIdentifier, SIGKILL) }
                guard waitForExit(2) else { return false }
            }
        }
        closePipes()
        return true
    }

    deinit { if !closed { _ = recover() } }
}

// The C state machine owns all phase, generation and barrier decisions.
// Swift owns actual child resources. All operations run on one serial owner.
private final class CollectionSessionResources {
    let factory: (PreparedResource) throws -> GuestWorker
    let mediaFactory: (() throws -> ARKOriginalMedia)?
    var pending: (CatalogGame, PreparedResource)?
    var worker: GuestWorker?
    var media: ARKOriginalMedia?
    var lastMediaStats: ARKMediaStats?
    var resource: PreparedResource?
    var game: CatalogGame?
    var stopped = false
    var failure: Error?

    init(mediaFactory: (() throws -> ARKOriginalMedia)?, factory: @escaping (PreparedResource) throws -> GuestWorker) {
        self.mediaFactory = mediaFactory; self.factory = factory
    }
    private func cleanupFailedStart() -> Bool {
        if let worker = worker {
            guard worker.recover() else { return false }
            stopped = true
        }
        if let media = media {
            guard media.drainAudio(recover:true), media.drainVideo(recover:true) else { return false }
        }
        worker = nil; media = nil; resource = nil; game = nil; stopped = false
        return true
    }
    func create(_ token: UnsafeMutableRawPointer) -> UnsafeMutableRawPointer? {
        guard worker == nil, media == nil, let (game, prepared) = pending else { return nil }
        resource = prepared; self.game = game; stopped = false
        do {
            // The optional native media consumer belongs to this game
            // generation, never a previous worker or the application window.
            media = try mediaFactory?()
            let child = try factory(prepared)
            worker = child
            try child.start()
            return token
        } catch {
            failure = error
            // Retain every unretired resource if cleanup cannot be proved.
            return cleanupFailedStart() ? nil : token
        }
    }
    func destroy() {
        guard (worker == nil || stopped), (media == nil || media!.closed) else {
            failure = CollectionError.shutdownFailed; return
        }
        lastMediaStats = media?.statistics()
        worker = nil; media = nil; resource = nil; game = nil; stopped = false
    }
}

final class CollectionSupervisor {
    enum Phase { case idle, active, blocked }
    private let state = UnsafeMutablePointer<ArkSession>.allocate(capacity: 1)
    private let descriptor = UnsafeMutablePointer<ArkGameAdapter>.allocate(capacity: 1)
    private let identifier = strdup("lotus-collection-worker")!
    private let owner: CollectionSessionResources
    private var ticket = ArkSessionTicket()

    init(mediaFactory: (() throws -> ARKOriginalMedia)? = nil, factory: @escaping (PreparedResource) throws -> GuestWorker) {
        owner = CollectionSessionResources(mediaFactory:mediaFactory,factory: factory)
        state.initialize(to: ArkSession())
        descriptor.initialize(to: ArkGameAdapter(
            id: UnsafePointer(identifier),
            preflight: { raw in
                guard let raw = raw else { return 0 }
                let context = Unmanaged<CollectionSessionResources>.fromOpaque(raw).takeUnretainedValue()
                return context.pending != nil ? 1 : 0
            },
            create: { raw in
                guard let raw = raw else { return nil }
                let pointer = UnsafeMutableRawPointer(mutating: raw)
                return Unmanaged<CollectionSessionResources>.fromOpaque(pointer).takeUnretainedValue().create(pointer)
            },
            destroy: { raw in
                guard let raw = raw else { return }
                Unmanaged<CollectionSessionResources>.fromOpaque(raw).takeUnretainedValue().destroy()
            }))
        precondition(ark_session_init(state, Unmanaged.passUnretained(owner).toOpaque(), { raw in
            guard let raw = raw else { return 0 }
            let context = Unmanaged<CollectionSessionResources>.fromOpaque(raw).takeUnretainedValue()
            return context.worker == nil && context.media == nil ? 1 : 0
        }) != 0)
    }

    var phase: Phase {
        switch state.pointee.phase {
        case ARK_SESSION_IDLE: return .idle
        case ARK_SESSION_RUNNING: return .active
        default: return .blocked
        }
    }
    var generation: UInt64 { state.pointee.serial }
    var game: CatalogGame? { owner.game }

    func accepts(_ value: UInt64) -> Bool {
        value == ticket.serial && ark_session_accepts(state, ticket) != 0
    }

    private func block() {
        if state.pointee.phase == ARK_SESSION_RUNNING {
            var next = ArkSessionTicket()
            if ark_session_begin_stop(state, &next) != 0 { ticket = next }
        }
        _ = ark_session_fail(state, ticket)
    }

    private func drain(recover: Bool) throws {
        func acknowledge(_ barrier: UInt32) throws {
            guard ark_session_ack(state,ticket,barrier) != 0 else {
                throw CollectionError.shutdownFailed
            }
        }
        do {
            // This diagnostic still has no asynchronous HID or feedback.
            // Serial STEP ownership prevents production after the child exits.
            try acknowledge(UInt32(ARK_SESSION_INPUT_SAFE))
            if let worker = owner.worker, !owner.stopped {
                guard recover ? worker.recover() : worker.shutdown() else {
                    throw CollectionError.shutdownFailed
                }
                owner.stopped = true
            }
            try acknowledge(UInt32(ARK_SESSION_PRODUCERS_STOPPED))
            // Prove actual independent media completion before the native
            // barrier acknowledgement. Never infer GPU drain from a timer.
            if let media = owner.media {
                guard media.drainAudio(recover:recover) else { throw CollectionError.shutdownFailed }
            }
            try acknowledge(UInt32(ARK_SESSION_AUDIO_DRAINED))
            if let media = owner.media {
                guard media.drainVideo(recover:recover) else { throw CollectionError.shutdownFailed }
            }
            try acknowledge(UInt32(ARK_SESSION_VIDEO_DRAINED))
        } catch {
            _ = ark_session_fail(state,ticket)
            throw error
        }
    }

    func launch(game: CatalogGame, source: URL) throws -> UInt64 {
        guard let spec = game.spec else { throw CollectionError.unavailable }
        guard phase != .blocked else { throw CollectionError.shutdownFailed }
        // Verify and prepare the immutable private resource before disturbing
        // the running guest. The C preflight sees only this prepared value.
        let prepared = try PreparedResource(source: source, spec: spec)
        owner.pending = (game, prepared); owner.failure = nil
        defer { owner.pending = nil }
        var next = ArkSessionTicket()
        let raw = Unmanaged.passUnretained(owner).toOpaque()
        guard ark_session_begin_launch(state, descriptor, raw, &next) != 0 else {
            throw CollectionError.shutdownFailed
        }
        ticket = next
        if state.pointee.phase == ARK_SESSION_DRAINING { try drain(recover: false) }
        let result = ark_session_finish(state, ticket)
        if let failure = owner.failure {
            // Startup failed and cleanup could not be confirmed: keep
            // the owned child and require explicit stop-only recovery.
            if result == ARK_SESSION_STARTED { block() }
            throw failure
        }
        guard result == ARK_SESSION_STARTED else { throw CollectionError.shutdownFailed }
        return generation
    }

    func step(port1: Int = 0, port2: Int = 0, fields: Int = 1, generation expected: UInt64? = nil) throws -> GuestFrame {
        guard accepts(expected ?? generation), let worker = owner.worker else { throw CollectionError.noSession }
        do {
            let frame = try worker.step(port1:port1,port2:port2,fields:fields)
            try owner.media?.consume(rgba:frame.rgba,pcm:frame.pcm)
            return frame
        } catch { block(); throw error }
    }

    func mediaSnapshot(generation expected:UInt64) throws -> Data {
        guard accepts(expected) else { throw CollectionError.noSession }
        do { return try owner.media?.latest() ?? Data() }
        catch { block(); throw error }
    }
    var mediaStatistics: ARKMediaStats? { owner.media?.statistics() }
    var retiredMediaStatistics: ARKMediaStats? { owner.lastMediaStats }

    func stop() throws {
        guard phase != .idle else { return }
        let recover = phase == .blocked
        var next = ArkSessionTicket()
        guard ark_session_begin_stop(state, &next) != 0 else { throw CollectionError.shutdownFailed }
        ticket = next
        try drain(recover: recover)
        guard ark_session_finish(state, ticket) == ARK_SESSION_STOPPED else {
            throw CollectionError.shutdownFailed
        }
    }

    deinit {
        // The application normally confirms stop on its owner queue before
        // teardown. If that fails, retain the resource/child and native
        // storage rather than silently destroying a potentially live worker.
        if phase != .idle { try? stop() }
        if phase != .idle { try? stop() }
        guard phase == .idle else {
            _ = Unmanaged.passRetained(owner)
            return
        }
        state.deinitialize(count: 1); state.deallocate()
        descriptor.deinitialize(count: 1); descriptor.deallocate()
        free(identifier)
    }
}
