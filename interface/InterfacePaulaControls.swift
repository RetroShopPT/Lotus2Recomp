#if PAULA_HD_RC2 && canImport(AppKit) && canImport(SwiftUI)
import AppKit
import SwiftUI

// A compact editor for the current Studio session. The monitor window and this
// view share a model. Only the host can start, stop or rebuild the audio graph.
@available(macOS 12.0, *)
public struct InterfacePaulaControls: View {
    public enum Tab: CaseIterable, Hashable { case sound, output, capture }
    public enum Preset: String, CaseIterable {
        case flat = "Flat", warm = "Warm", clarity = "Clarity"
        public var gains: PaulaStudioEQ {
            switch self {
            case .flat: return .init()
            case .warm: return .init(bass: 3, middle: 0, treble: -2)
            case .clarity: return .init(bass: -1, middle: 2, treble: 2)
            }
        }
    }
    @ObservedObject private var model: PaulaStudioModel
    private let send: (InterfacePaulaAction) -> Void
    private let supported: Set<InterfacePaulaAction>
    private let language: InterfaceLanguage
    @State private var tab: Tab

    public init(model: PaulaStudioModel, supported: Set<InterfacePaulaAction>, language: InterfaceLanguage,
                initialTab: Tab = .sound, send: @escaping (InterfacePaulaAction) -> Void) {
        self.model = model; self.supported = supported; self.language = language
        self.send = send; self._tab = State(initialValue: initialTab)
    }
    private func t(_ key: InterfaceStudioText) -> String { key.text(language) }

    /// The host revalidates pause, export and session ownership on dispatch.
    public static func state(model: PaulaStudioModel, supported: Set<InterfacePaulaAction>,
                             paused: Bool, exporting: Bool) -> InterfacePaulaState {
        .init(supported: supported, paused: paused, recording: model.recording, exporting: exporting,
              canExport: model.canExport, canExportVoices: model.canExportVoices, eqValid: model.eq.valid,
              routeValid: model.selectedOutput == 0 || model.outputDevices.contains { $0.id == model.selectedOutput })
    }
    #if PAULA_HD_RC7
    static func clockLabel(_ clock: PaulaAVTimeline.Reading, language: InterfaceLanguage) -> String {
        if clock.packets == 0 && clock.faults == 0 {
            return "A/V  ·  " + InterfaceStudioText.avWaiting.text(language)
        }
        let offset = InterfaceStudioText.sampleOffset.text(language)
        let faults = InterfaceStudioText.avFaults.text(language)
        return "A/V  ·  \(offset)  \(clock.maxSampleError)  ·  \(faults)  \(clock.faults)"
    }
    #endif

    private func accepts(_ action: InterfacePaulaAction) -> Bool {
        action.allowed(in: Self.state(model: model, supported: supported, paused: true, exporting: false))
    }
    private func request(_ action: InterfacePaulaAction) {
        if accepts(action) { send(action) }
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("PAULA HD").font(.system(.headline, design: .monospaced)).bold().foregroundColor(.cyan)
                Text(model.renderer).font(.callout).lineLimit(1)
                Spacer()
                Button(t(.monitor)) { request(.monitor) }.disabled(!accepts(.monitor))
                    .help(t(.monitorTip))
            }
            Picker("Paula HD", selection: $tab) {
                Text(t(.sound)).tag(Tab.sound)
                Text(t(.output)).tag(Tab.output)
                Text(t(.capture)).tag(Tab.capture)
            }.pickerStyle(.segmented).labelsHidden()
            switch tab {
            case .sound: sound.disabled(model.recording)
            case .output: output.disabled(model.recording)
            case .capture: capture
            }
            Spacer(minLength: 0)
            #if PAULA_HD_RC7
            if let clock = model.guestClock {
                Text(Self.clockLabel(clock, language: language))
                    .font(.system(.caption, design: .monospaced))
                    .foregroundColor(clock.faults == 0 ? (clock.packets == 0 ? .secondary : .cyan) : .orange)
                    .lineLimit(1).minimumScaleFactor(0.82)
                    .help(t(.avTip))
            }
            #endif
            Text(model.recording ? t(.armed) : model.status)
                .font(.caption).foregroundColor(.secondary).lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.25)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.cyan.opacity(0.3)))
        .controlSize(.small)
        .preferredColorScheme(.dark)
    }

    private var sound: some View {
        VStack(spacing: 8) {
            HStack {
                Button(t(.original)) { request(.original) }.disabled(!accepts(.original))
                Button("Spatial 3D · " + t(.headphones) + "…") { request(.spatial) }.disabled(!accepts(.spatial))
                Spacer()
                Button(t(.applyEQ)) { request(.eq) }.disabled(!accepts(.eq)).buttonStyle(.borderedProminent)
            }
            HStack {
                Text("DIGITAL HD  /  EQ").font(.system(.caption, design: .monospaced)).foregroundColor(.cyan)
                Spacer()
                ForEach(Preset.allCases, id: \.self) { p in
                    Button(p.rawValue) { model.eq = p.gains }
                        .help(t(.loadEQ)).disabled(!supported.contains(.eq))
                }
            }
            band(t(.bass), $model.eq.bass)
            band(t(.mid), $model.eq.middle)
            band(t(.treble), $model.eq.treble)
        }
    }
    private func band(_ name: String, _ gain: Binding<Float>) -> some View {
        HStack {
            Text(name).frame(width: 68, alignment: .leading)
            Slider(value: gain, in: -12...12, step: 0.5).accessibilityLabel(name).disabled(!supported.contains(.eq))
            Text(String(format: "%+.1f dB", gain.wrappedValue))
                .font(.system(.body, design: .monospaced)).frame(width: 82, alignment: .trailing)
        }
    }
    private var output: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Picker(t(.device), selection: $model.selectedOutput) {
                    Text(t(.system)).tag(UInt32(0))
                    ForEach(model.outputDevices) { d in Text(d.name).lineLimit(1).tag(d.id) }
                }.frame(maxWidth: .infinity).disabled(!supported.contains(.output))
                Button(t(.refresh)) { request(.refresh) }.disabled(!accepts(.refresh))
            }
            Picker(t(.buffer), selection: $model.bufferProfile) {
                ForEach(PaulaBufferProfile.allCases, id: \.rawValue) { p in Text(p.title).tag(p) }
            }.disabled(!supported.contains(.output))
            if let b = model.bufferReading {
                Text(t(.active) + "  ·  " + b.profile.title + String(format: "  ·  %.1f ms", Double(b.targetFrames) / 48))
                    .font(.callout)
            }
            Text(t(.session))
                .font(.caption).foregroundColor(.secondary)
            Button(t(.applyOutput)) { request(.output) }.disabled(!accepts(.output)).buttonStyle(.borderedProminent)
        }
    }
    private var capture: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Button(model.recording ? t(.stop) : t(.arm)) { request(.capture) }.disabled(!accepts(.capture))
                Text(String(format: "%.2f / 30 s", Double(model.frames) / 48000)).monospacedDigit()
                Spacer()
                Toggle(t(.voices), isOn: $model.captureVoices)
                     .disabled(!supported.contains(.capture) || !supported.contains(.voices) || model.recording || model.canExport)
            }
            Picker(t(.export), selection: $model.masterFormat) {
                ForEach(PaulaMasterFormat.allCases, id: \.rawValue) { f in Text(f.rawValue).tag(f) }
            }.disabled(!supported.contains(.master))
            Toggle(t(.mastering), isOn: $model.enhanceMaster)
                .disabled(!supported.contains(.master) || model.masterFormat == .original)
            HStack {
                Button(t(.flac)) { request(.master) }.disabled(!accepts(.master))
                Button(t(.stems)) { request(.voices) }.disabled(!accepts(.voices))
                Spacer()
                Button(t(.discard)) { request(.discard) }.disabled(!accepts(.discard))
            }
            Text(t(.privacy)).font(.caption)
        }
    }
    @MainActor public static func host(model: PaulaStudioModel, supported: Set<InterfacePaulaAction>, language: InterfaceLanguage, send: @escaping (InterfacePaulaAction) -> Void) -> NSView {
        let v = NSHostingView(rootView: Self(model: model, supported: supported, language: language, send: send))
        v.identifier = NSUserInterfaceItemIdentifier("Interface.PaulaHD")
        v.translatesAutoresizingMaskIntoConstraints = false
        v.heightAnchor.constraint(equalToConstant: 326).isActive = true
        return v
    }
}
#endif
