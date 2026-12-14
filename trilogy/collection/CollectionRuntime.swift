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

    init(executable: URL, resource: PreparedResource, timeout: TimeInterval = 5) throws {
        self.timeout = timeout
        process.executableURL = executable
        process.arguments = ["--pal", resource.file.path]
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

    func shutdown() -> Bool {
        if closed { return true }
        if launched, process.isRunning {
            if usable {
                do { try send("QUIT\n"); _ = try line() } catch { }
            }
            usable = false
            if !waitForExit(0.2) {
                process.terminate()
                if !waitForExit(0.3) {
                    // Only the child created by this object; never arbitrary PIDs.
                    if process.isRunning { Darwin.kill(process.processIdentifier, SIGKILL) }
                    guard waitForExit(1) else { return false }
                }
            }
        }
        try? input.fileHandleForWriting.close()
        try? output.fileHandleForReading.close()
        closed = true
        usable = false
        return true
    }

    deinit { _ = shutdown() }
}

final class CollectionSupervisor {
    enum Phase { case idle, active, blocked }
    private(set) var phase: Phase = .idle
    private(set) var generation: UInt64 = 0
    private(set) var game: CatalogGame?
    private var worker: GuestWorker?
    private var resource: PreparedResource?
    private let factory: (PreparedResource) throws -> GuestWorker

    init(factory: @escaping (PreparedResource) throws -> GuestWorker) { self.factory = factory }

    // Single owner only. Preflight before touching a running session.
    func launch(game: CatalogGame, source: URL) throws -> UInt64 {
        guard let spec = game.spec else { throw CollectionError.unavailable }
        guard generation < UInt64.max else { throw CollectionError.shutdownFailed }
        let prepared = try PreparedResource(source: source, spec: spec)
        try stop()
        generation += 1
        let newWorker = try factory(prepared)
        resource = prepared
        worker = newWorker
        self.game = game
        phase = .blocked
        do { try newWorker.start() }
        catch { try stop(); throw error }
        phase = .active
        return generation
    }

    func accepts(_ value: UInt64) -> Bool { phase == .active && generation == value }

    func step(port1: Int = 0, port2: Int = 0, fields: Int = 1) throws -> GuestFrame {
        guard phase == .active, let worker = worker else { throw CollectionError.noSession }
        do { return try worker.step(port1: port1, port2: port2, fields: fields) }
        catch {
            // Reject stale events before draining; preserve blocked ownership on failure.
            try stop()
            throw error
        }
    }

    func stop() throws {
        guard phase != .idle else { return }
        phase = .blocked
        guard let worker = worker, worker.shutdown() else { throw CollectionError.shutdownFailed }
        self.worker = nil
        resource = nil
        game = nil
        phase = .idle
    }

    deinit { try? stop() }
}
