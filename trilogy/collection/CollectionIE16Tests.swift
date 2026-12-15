import AppKit
import GameController
import SwiftUI

@available(macOS 12.0, *)
@MainActor func collectionIE16Tests() throws {
    func check(_ ok: Bool, _ why: String) throws {
        if !ok { throw CollectionError.protocolError("IE16 " + why) }
    }
    // Apple snapshot controllers are writable, isolated from connected hardware.
    // These are synthetic inputs through the same GC element reader as the sheet.
    let first = GCController.withExtendedGamepad()
    let second = GCController.withExtendedGamepad()
    guard first.isSnapshot, second.isSnapshot, let pad = first.extendedGamepad,
          let spare = second.extendedGamepad else { throw CollectionError.protocolError("No extended snapshots") }
    var router = CollectionControllerInput()
    var page: UUID? = UUID()
    var devices = [first]
    var t = 0.0
    func sample(_ seconds: Double = 0.02) -> InterfaceMenuCommand? {
        t += seconds
        return router.poll(devices, page: page, now: t)
    }
    pad.buttonA.setValue(1)
    try check(sample() == nil, "held confirm on open")
    pad.buttonA.setValue(0)
    try check(sample() == nil, "arm")
    pad.dpad.setValueForXAxis(-1, yAxis: 0)
    try check(sample() == .left && sample(0.20) == nil && sample(0.20) == .left, "direction repeat")
    pad.dpad.setValueForXAxis(-1, yAxis: 1)
    try check(sample() == nil, "diagonal")
    pad.dpad.setValueForXAxis(0, yAxis: 1)
    try check(sample() == nil, "ambiguous release")
    pad.dpad.setValueForXAxis(0, yAxis: 0)
    _ = sample()
    pad.leftThumbstick.setValueForXAxis(0.45, yAxis: 0)
    try check(sample() == nil, "stick transition")
    pad.leftThumbstick.setValueForXAxis(0.85, yAxis: 0)
    try check(sample() == .right, "slow stick travel")
    pad.leftThumbstick.setValueForXAxis(0.45, yAxis: 0)
    try check(sample() == nil, "stick threshold chatter")
    pad.leftThumbstick.setValueForXAxis(0.85, yAxis: 0)
    try check(sample() == nil, "stick repeat before delay")
    pad.leftThumbstick.setValueForXAxis(0, yAxis: 0)
    _ = sample()
    pad.leftThumbstick.setValueForXAxis(0, yAxis: -1)
    try check(sample() == .down, "left stick")
    pad.leftThumbstick.setValueForXAxis(0, yAxis: 0)
    _ = sample()
    pad.buttonA.setValue(1)
    try check(sample() == .confirm && sample(1) == nil, "single confirm")
    page = UUID()
    try check(sample() == nil, "confirm crossed page")
    pad.buttonA.setValue(0)
    _ = sample()
    pad.buttonB.setValue(1)
    pad.buttonX.setValue(1)
    try check(sample() == nil, "unmapped chord")
    pad.buttonX.setValue(0)
    try check(sample() == nil, "partial release")
    pad.buttonB.setValue(0)
    _ = sample()
    page = nil
    _ = sample()
    pad.buttonB.setValue(1)
    page = UUID()
    try check(sample() == nil, "focus return")
    pad.buttonB.setValue(0)
    _ = sample()
    spare.buttonA.setValue(1)
    devices = [second, first]
    try check(sample() == nil, "second controller stole focus")
    devices = [second]
    try check(sample() == nil, "held A on replacement")
    spare.buttonA.setValue(0)
    _ = sample()
    spare.buttonB.setValue(1)
    try check(sample() == .back && sample(2) == nil, "single back")
    devices = []
    try check(sample() == nil, "disconnected")
    devices = [second]
    try check(sample() == nil, "held B on reconnect")
    spare.buttonB.setValue(0)
    _ = sample()
    let catalog = CollectionMenuModel(selected: "lotus2", language: .english, read: { "lotus2" })!
    var selected = 0
    spare.dpad.setValueForXAxis(-1, yAxis: 0)
    if let direction = sample() { catalog.command(direction) { selected += 1 } }
    spare.dpad.setValueForXAxis(0, yAxis: 0)
    _ = sample()
    spare.buttonA.setValue(1)
    if let confirm = sample() { catalog.command(confirm) { selected += 1 } }
    try check(selected == 1 && catalog.finish() == "lotus1", "catalog selection")
    print("PASS IE16 synthetic Apple controllers: D-pad, stick, A/B, repeats, chords, page, focus, ownership, reconnect, catalog")

    let suite = "TrilogyIE16Test." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let store = InterfaceGameVisualStore(defaults: defaults)
    let actual: CollectionVisualSelection? = .baseline
    var commits = 0, closed = 0
    let model = CollectionVisualEditor(store: store, language: .portuguese,
        presentation: .init(mode: .bigPicture), read: { actual },
        commit: { _, _ in commits += 1; return nil })
    defer { model.invalidate() }
    func activate(_ item: InterfaceVisualControl) throws {
        guard var n = model.navigator, n.focus(item) else { throw CollectionError.protocolError("Missing visual tile") }
        model.updateNavigation(n)
        model.command(.confirm) { closed += 1 }
    }
    func submitText(_ text: String) throws -> InterfaceKeyboardCompletion {
        model.typeNatively { _ in text }
        guard var editor = model.keyboard, case .completed(let result) = editor.activate(.done, editorID: editor.id)
        else { throw CollectionError.protocolError("Missing enabled keyboard Done") }
        model.updateKeyboard(editor)
        model.completeText(result)
        return result
    }
    func render(_ label: String, _ editor: CollectionVisualEditor) throws {
        guard #available(macOS 13.0, *), ProcessInfo.processInfo.environment["TRILOGY_IE16_RENDER"] == "1" else { return }
        let sheet = CollectionVisualEditorSheet(model: editor, typeText: { _ in nil }, done: {})
        for (w, h) in [(640, 500), (1040, 720)] {
            // ImageRenderer skips AppKit-backed controls and virtualized rows.
            // Lay out a real host offscreen without ordering it in or taking focus.
            let bounds = NSRect(x: 0, y: 0, width: CGFloat(w), height: CGFloat(h))
            let window = NSWindow(contentRect: bounds, styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.appearance = NSAppearance(named: .darkAqua)
            let host = NSHostingView(rootView: sheet.frame(width: CGFloat(w), height: CGFloat(h))
                .background(Color(nsColor: .windowBackgroundColor)).environment(\.colorScheme, .dark))
            window.contentView = host
            window.setContentSize(bounds.size)
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.08))
            host.layoutSubtreeIfNeeded()
            guard let bitmap = host.bitmapImageRepForCachingDisplay(in: bounds) else {
                throw CollectionError.protocolError("IE16 bitmap allocation")
            }
            host.cacheDisplay(in: bounds, to: bitmap)
            try check(bitmap.size == bounds.size && bitmap.pixelsWide >= w && bitmap.pixelsHigh >= h, "render bounds")
            if editor.keyboard != nil {
                let columns = InterfaceVirtualKeyboard.columns(contentWidth: Double(w) - 2*editor.presentation.padding - 4,
                                                               bigPicture: editor.presentation.mode == .bigPicture)
                try check(editor.keyboard?.columns == columns, "keyboard did not lay out its grid")
            }
            if let output = ProcessInfo.processInfo.environment["TRILOGY_IE16_PREVIEW_DIR"] {
                let file = URL(fileURLWithPath: output).appendingPathComponent("\(label)-\(w).png")
                guard let png = bitmap.representation(using: .png, properties: [:]) else {
                    throw CollectionError.protocolError("IE16 preview export")
                }
                try png.write(to: file, options: .withoutOverwriting)
            }
            window.contentView = nil
            window.close()
        }
        print("PASS IE16 host view \(label) at 640x500 and 1040x720")
    }
    try activate(.search)
    try check(model.keyboard?.purpose == .search, "search editor missing")
    let originalDraft = model.navigator?.snapshot.draft
    model.changeMode(3)
    model.command(.next) { closed += 1 }
    model.command(.confirm) { closed += 1 }
    try check(model.mode == 0 && model.navigator?.snapshot.draft == originalDraft && commits == 0, "input leaked")
    model.typeNatively { _ in "CRT" }
    try render("keyboard", model)
    model.command(.back) { closed += 1 }
    try check(model.keyboard == nil && closed == 0 && model.navigator?.snapshot.query == "", "cancel changed query")
    try activate(.search)
    let activeKeyboard = model.keyboard!.id
    page = activeKeyboard
    try check(sample() == nil, "held controller submit entered keyboard")
    spare.buttonA.setValue(0)
    _ = sample()
    spare.dpad.setValueForXAxis(1, yAxis: 0)
    if let direction = sample() { model.command(direction) { closed += 1 } }
    spare.dpad.setValueForXAxis(0, yAxis: 0)
    _ = sample()
    spare.buttonA.setValue(1)
    if let button = sample() { model.command(button) { closed += 1 } }
    try check(model.keyboard?.page == .accents && model.navigator?.snapshot.query == "" && closed == 0,
              "snapshot must address only the visible keyboard")
    let search = try submitText("rgb")
    try check(model.navigator?.snapshot.query == "rgb" && commits == 0, "query submission")
    try activate(.search)
    model.completeText(search)
    model.finishTyping(id: search.editorID)
    try check(model.keyboard != nil, "replayed search closed new keyboard")
    model.command(.back) { closed += 1 }
    try check(model.navigator?.snapshot.query == "rgb", "cancel discarded earlier query")
    try activate(.clearSearch)
    try activate(.option("rgb"))
    try activate(.apply)
    try check(commits == 1 && model.banner?.event.severity == .error && actual == .baseline, "false success")
    try render("failed-apply", model)
    model.expireNotices(now: model.banner!.expiresAt)
    try check(model.banner == nil && model.notice != nil, "error must outlive OSD")
    model.invalidate()
    let profiles = CollectionVisualEditor(store: store, language: .portuguese,
        presentation: .init(mode: .bigPicture), read: { actual }, commit: { _, _ in commits += 1; return nil })
    defer { profiles.invalidate() }
    profiles.changeMode(3)
    func open(_ item: String) throws {
        guard let request = profiles.profileEditor?.navigator.request(for: item) else {
            throw CollectionError.protocolError("Missing IE16 profile tile")
        }
        profiles.receiveProfile(.menu(request)) { closed += 1 }
    }
    func finishProfile(_ text: String) throws -> InterfaceKeyboardCompletion {
        profiles.typeNatively { _ in text }
        // Mirror the SwiftUI panel's binding write followed by its completion.
        guard var bound = profiles.profileEditor, var k = bound.keyboard,
              case .completed(let result) = k.activate(.done, editorID: k.id)
        else { throw CollectionError.protocolError("Missing profile keyboard Done") }
        bound.updateKeyboard(k)
        profiles.updateProfileEditor(bound)
        profiles.receiveProfile(.completed(result)) { closed += 1 }
        return result
    }
    guard let oldEditor = profiles.profileEditor,
          let original = oldEditor.navigator.request(for: "capture"),
          let tile = oldEditor.navigator.snapshot.item("capture"),
          let mask = oldEditor.shadowMask(for: tile), profiles.profilePreview(mask) != nil
    else { throw CollectionError.protocolError("Missing IE16 profile preview") }
    page = profiles.navigationPage
    try check(page == profiles.profileScope && sample() == nil, "held confirm crossed to profiles")
    spare.buttonA.setValue(0)
    _ = sample()
    spare.buttonA.setValue(1)
    if let button = sample() { profiles.command(button) { closed += 1 } }
    page = profiles.navigationPage
    try check(page == profiles.keyboard?.id && page != nil && sample(1) == nil, "held A crossed to typing")
    spare.buttonA.setValue(0)
    _ = sample()
    spare.buttonB.setValue(1)
    if let button = sample() { profiles.command(button) { closed += 1 } }
    page = profiles.navigationPage
    try check(profiles.keyboard == nil && closed == 0 && sample(1) == nil && page != original.scope.pageID,
              "held B closed the sheet after cancel")
    spare.buttonB.setValue(0)
    _ = sample()
    profiles.updateProfileEditor(oldEditor)
    profiles.receiveProfile(.menu(original)) { closed += 1 }
    try check(profiles.keyboard == nil && profiles.navigationPage == page, "stale binding or tile")
    try open("capture")
    let capture = try finishProfile("  CRT  ")
    profiles.completeText(capture)
    guard let id = profiles.library?.profiles.first?.id else { throw CollectionError.protocolError("Missing saved profile") }
    try check(profiles.library?.profiles.count == 1 && profiles.library?.profile(id)?.name == "CRT" &&
              profiles.banner?.event.severity == .success, "one-shot capture")
    try render("profile", profiles)
    try open("capture")
    let obsolete = profiles.profileEditor!
    let duplicate = try finishProfile("crt")
    let retry = profiles.keyboard?.id
    profiles.updateProfileEditor(obsolete)
    profiles.completeText(duplicate)
    profiles.finishTyping(id: duplicate.editorID)
    try check(retry != nil && retry != duplicate.editorID && profiles.keyboard?.id == retry &&
              profiles.keyboard?.text == "crt" && profiles.profileEditor?.feedback == .profileDuplicate &&
              profiles.library?.profiles.count == 1, "duplicate did not preserve input")
    try render("duplicate", profiles)
    _ = try finishProfile("LCD")
    guard let extra = profiles.library?.profiles.last?.id, extra != id else {
        throw CollectionError.protocolError("Retry did not create an independent profile")
    }
    let oldPage = profiles.profileScope
    try open(id.uuidString)
    try check(profiles.keyboard?.text == "CRT", "rename initial text")
    _ = try finishProfile("lcd")
    try check(profiles.keyboard?.text == "lcd" && profiles.library?.profile(id)?.name == "CRT", "duplicate rename")
    profiles.typeNatively { _ in "RGB" }
    profiles.finishTyping(id: profiles.keyboard!.id)
    try check(profiles.library?.profile(id)?.name == "RGB", "rename")
    profiles.profile(oldPage, .remove(extra))
    try check(profiles.library?.profile(extra) != nil, "stale deletion")
    profiles.profile(profiles.profileScope, .remove(extra))
    try check(profiles.library?.profile(extra) == nil && profiles.library?.profiles.count == 1, "verified removal")
    try open(id.uuidString)
    let current = try store.load(gameID: "ultimate-lotus-2")
    var other = current.archive.library
    try other.rename(id, to: "External")
    try store.replace(.init(gameID: current.archive.gameID, library: other), expected: current)
    _ = try finishProfile("Obsolete")
    try check(profiles.banner?.event.severity == .error && profiles.notice != nil, "silent stale edit")
    profiles.profile(profiles.profileScope, .recall(id))
    let final = try store.load(gameID: current.archive.gameID)
    try check(final.archive.library == other && commits == 1, "stale save or recall")
    profiles.invalidate()
    var live = actual
    let stale = CollectionVisualEditor(store: store, language: .english, presentation: .init(),
        read: { live }, commit: { _, _ in commits += 1; return nil })
    stale.changeMode(3)
    stale.command(.confirm) { closed += 1 }
    guard let pending = stale.keyboard?.id else { throw CollectionError.protocolError("No stale renderer draft") }
    stale.typeNatively { _ in "Invalidated" }
    live = nil
    stale.finishTyping(id: pending)
    let protected = try store.load(gameID: current.archive.gameID)
    try check(stale.profileEditor == nil && stale.keyboard == nil && protected.archive == final.archive &&
              commits == 1 && closed == 0, "renderer disappeared while typing")
    stale.invalidate()
    print("PASS IE16 profile swatches, gamepad rearm, duplicate capture/rename, retry, stale bindings, delete and invalidation")
    try check(profiles.banner == nil && profiles.keyboard == nil, "editor cleanup")
    print("PASS IE16 editor isolation, one-shot search/cancel, failed readback, OSD expiry, profile capture/rename and stale store")
}
