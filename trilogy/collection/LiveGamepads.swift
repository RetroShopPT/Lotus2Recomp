import Foundation
import GameController

// The live host samples directly before one STEP. The IE16 sheet router is
// independent and cannot make a play assignment or trigger a worker request.
struct LiveGamepads {
    enum Mode: Int, CaseIterable {
        case keyboard, automatic, swapped
        var title: String {
            switch self {
            case .keyboard: return "Keyboard only"
            case .automatic: return "Gamepads + Keys"
            case .swapped: return "Gamepads swapped"
            }
        }
    }

    private struct Binding {
        let device: GCController
        let token = UUID().uuidString
    }

    private struct Axis {
        var sign = 0
        mutating func read(_ value: Float) -> Int {
            if value >= 0.65 { sign = 1 }
            else if value <= -0.65 { sign = -1 }
            else if Float(sign) * value < 0.31 { sign = 0 }
            return sign
        }
    }

    private struct Port {
        var connection: String?
        var neutral = 0
        var x = Axis(), y = Axis()
        var label = "Keys"

        mutating func read(_ id: String, pad: GCExtendedGamepad, name: String) -> Int {
            if id != connection { self = Port(); connection = id }
            let dx = pad.dpad.xAxis.value, dy = pad.dpad.yAxis.value
            let sx = pad.leftThumbstick.xAxis.value, sy = pad.leftThumbstick.yAxis.value
            guard [dx, dy, sx, sy, pad.buttonA.value].allSatisfy({ $0.isFinite && abs($0) <= 1 }) else {
                self = Port()
                label = "Invalid input"
                return 0
            }
            if neutral < 2 {
                let clear = abs(dx) < 0.31 && abs(dy) < 0.31 && abs(sx) < 0.31 &&
                    abs(sy) < 0.31 && pad.buttonA.value < 0.31 && !pad.buttonA.isPressed
                neutral = clear ? neutral + 1 : 0
                label = neutral == 2 ? name : "Release controls"
                return 0
            }
            let horizontal = x.read(sx), vertical = y.read(sy)
            var bits = 0
            if dx <= -0.5 || horizontal < 0 { bits |= 1 }
            if dx >= 0.5 || horizontal > 0 { bits |= 2 }
            if dy >= 0.5 || vertical > 0 { bits |= 4 }
            if dy <= -0.5 || vertical < 0 { bits |= 8 }
            if pad.buttonA.isPressed { bits |= 16 }
            return bits
        }
    }

    // A held control must not cross a pause, sheet, focus or connection boundary.
    // Only the two endpoints assigned at the last live poll can own the panel.
    enum PanelCommand { case menu, studio }
    private var participants = Set<String>()
    private var ready = Set<String>()
    var hasPanelController: Bool { mode != .keyboard && !participants.isEmpty }
    mutating func resetPanelInput() { ready.removeAll(keepingCapacity: true) }

    mutating func panelCommand(paused: Bool) -> PanelCommand? {
        guard mode != .keyboard else { return nil }
        var pending: PanelCommand?
        for binding in bindings.values where participants.contains(binding.token) {
            guard let pad = binding.device.extendedGamepad else { continue }
            let menu = pad.buttonMenu.isPressed
            let studio = paused && pad.buttonX.isPressed
            if !menu && !studio {
                ready.insert(binding.token)
            } else if ready.remove(binding.token) != nil {
                if menu { pending = .menu }
                else if pending == nil { pending = .studio }
            }
        }
        // Coalesce simultaneous presses into one transition.
        if pending != nil { resetPanelInput() }
        return pending
    }

    private var routing = AmigaPlayerRouting()
    private var bindings = [ObjectIdentifier: Binding]()
    private var ports = [Port(), Port()]
    private(set) var mode: Mode = .keyboard
    private(set) var last = (0, 0)
    var summary: String {
        if mode == .keyboard { return "Port 1   Arrows + Space     ·     Port 2   WASD + F" }
        return "Port 1   \(ports[0].label)     ·     Port 2   \(ports[1].label)"
    }

    mutating func configure(_ next: Mode) {
        if next == .keyboard { self = LiveGamepads(); return }
        mode = next
        suspend()
    }

    mutating func suspend() {
        resetPanelInput()
        ports = [Port(), Port()]
        last = (0, 0)
    }

    // One disconnected endpoint must never transfer a held button to a
    // replacement, even if the system reconnects the very same object.
    mutating func disconnect(_ device: GCController) {
        guard let old = bindings.removeValue(forKey: ObjectIdentifier(device)) else { return }
        participants.remove(old.token)
        ready.remove(old.token)
        for i in ports.indices where ports[i].connection == old.token {
            ports[i] = Port()
            if i == 0 { last.0 = 0 } else { last.1 = 0 }
        }
    }

    private static func resolve(_ bits: Int) -> Int {
        var safe = bits & 31
        if bits & 3 == 3 { safe &= ~3 }
        if bits & 12 == 12 { safe &= ~12 }
        return safe
    }

    mutating func poll(devices: [GCController], keys: (Int, Int)) -> (Int, Int) {
        guard mode != .keyboard else { last = keys; return keys }
        var active = [ObjectIdentifier: Binding]()
        var gamepads = [String: GCExtendedGamepad]()
        var endpoints = [AmigaControllerSample]()
        for device in devices {
            let key = ObjectIdentifier(device)
            guard active[key] == nil, let pad = device.extendedGamepad else { continue }
            let binding = bindings[key] ?? Binding(device: device)
            active[key] = binding
            gamepads[binding.token] = pad
            let name = String((device.vendorName ?? "Gamepad").prefix(22))
            endpoints.append(AmigaControllerSample(model: "GC", connection: binding.token,
                name: name.isEmpty ? "Gamepad" : name, buttons: 0, directions: 0, gameController: true))
        }
        bindings = active
        let assigned = routing.resolve(endpoints)
        participants.removeAll(keepingCapacity: true)
        var result = [keys.0, keys.1]
        for i in ports.indices {
            let slot = mode == .swapped ? 1 - i : i
            guard let source = assigned[slot], let pad = gamepads[source.connection] else {
                ports[i] = Port()
                continue
            }
            participants.insert(source.connection)
            result[i] |= ports[i].read(source.connection, pad: pad, name: source.name)
        }
        ready.formIntersection(participants)
        last = (Self.resolve(result[0]), Self.resolve(result[1]))
        return last
    }
}
