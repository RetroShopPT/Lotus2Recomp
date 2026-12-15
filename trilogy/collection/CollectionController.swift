import AppKit
import GameController

/// One extended controller owns the active sheet until it disconnects.
/// Nothing here opens a sheet, launches a guest or changes gameplay input.
@available(macOS 12.0, *)
struct CollectionControllerInput {
    private var router = InterfaceInputRouter()
    private var owner: GCController?
    private var page: UUID?
    // A new owner or page requires neutral even for a partly tilted stick.
    private var stickHeld = true

    mutating func reset() { self = Self() }

    mutating func poll(_ devices: [GCController], page: UUID?, now: Double) -> InterfaceMenuCommand? {
        guard let page = page else { reset(); return nil }
        if self.page != page || !devices.contains(where: { $0 === owner }) {
            reset()
            self.page = page
            owner = devices.first { $0.extendedGamepad != nil }
        }
        guard let owner = owner, let pad = owner.extendedGamepad else {
            reset()
            return nil
        }
        let mask = mask(pad)
        return router.poll(device: String(describing: ObjectIdentifier(owner)),
                           mask: mask, now: now, active: true).map(InterfaceMenuCommand.init)
    }

    private mutating func mask(_ pad: GCExtendedGamepad) -> UInt8 {
        // Use separate engage and release thresholds. Slow travel through
        // the dead band must not disarm the router before the first move.
        func direction(_ d: GCControllerDirectionPad, threshold: Float) -> UInt32 {
            func axis(_ value: Float, minus: UInt32, plus: UInt32) -> UInt32 {
                if !value.isFinite { return 16 }
                if value >= threshold { return plus }
                if value <= -threshold { return minus }
                return 0
            }
            return axis(d.xAxis.value, minus: 1, plus: 2) | axis(d.yAxis.value, minus: 8, plus: 4)
        }
        let cross = direction(pad.dpad, threshold: 0.50)
        let stick = direction(pad.leftThumbstick, threshold: stickHeld ? 0.31 : 0.65)
        stickHeld = stick != 0
        let travel = direction(pad.leftThumbstick, threshold: 0.31) != 0
        let other = travel && (cross != 0 || pad.buttonA.isPressed || pad.buttonB.isPressed) ||
            direction(pad.rightThumbstick, threshold: 0.31) != 0 ||
            pad.buttonX.isPressed || pad.buttonY.isPressed || pad.buttonMenu.isPressed ||
            pad.buttonOptions?.isPressed == true || pad.buttonHome?.isPressed == true ||
            pad.leftShoulder.isPressed || pad.rightShoulder.isPressed ||
            pad.leftTrigger.isPressed || pad.rightTrigger.isPressed ||
            pad.leftThumbstickButton?.isPressed == true || pad.rightThumbstickButton?.isPressed == true
        var buttons: UInt64 = other ? 4 : 0
        if pad.buttonA.isPressed { buttons |= 1 }
        if pad.buttonB.isPressed { buttons |= 2 }
        return InterfaceCommand.normalizedMask(directions: cross | stick, buttons: buttons)
    }
}

/// A sheet installs this sampler only for its own lifetime. Default mode suspends
/// sampling while AppKit owns a native dialog or menu tracking loop.
@available(macOS 12.0, *)
@MainActor final class CollectionControllerSampler: NSObject {
    private var input = CollectionControllerInput()
    private weak var sheet: CollectionMenuWindow?
    private var timer: Timer?
    private var observers: [NSObjectProtocol] = []

    func start(on window: CollectionMenuWindow) {
        stop()
        sheet = window
        let center = NotificationCenter.default
        for name in [NSWindow.didResignKeyNotification, NSApplication.didResignActiveNotification,
                     NSMenu.didBeginTrackingNotification, NSNotification.Name.GCControllerDidDisconnect] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.resetInput() }
            })
        }
        let poller = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self = self, let sheet = self.sheet else { timer.invalidate(); return }
                self.sample(sheet)
            }
        }
        timer = poller
        RunLoop.main.add(poller, forMode: .default)
    }

    private func resetInput() { input.reset() }
    func stop() {
        timer?.invalidate()
        timer = nil
        for token in observers { NotificationCenter.default.removeObserver(token) }
        observers.removeAll()
        sheet = nil
        resetInput()
    }

    private func sample(_ window: CollectionMenuWindow) {
        guard NSApp.isActive, NSApp.modalWindow == nil, window.isKeyWindow,
              window.isVisible, window.sheetParent?.attachedSheet === window,
              window.attachedSheet == nil, window.customNavigationAllowed(),
              !(window.firstResponder is NSTextView), !(window.firstResponder is NSTextField),
              let route = window.route else { resetInput(); return }
        if let command = input.poll(GCController.controllers(), page: window.navigationPage(),
                                    now: ProcessInfo.processInfo.systemUptime) {
            route(command)
        }
    }
}
