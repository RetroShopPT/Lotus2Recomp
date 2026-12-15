#if PAULA_HD_RC2
import AppKit
import SwiftUI

// A compact editor for the running RC6 session. The monitor window and this
// view share a model. Only the host can start, stop or rebuild the audio graph.
struct LotusPaulaControls: View {
    enum Action { case original, spatial, eq, refresh, output, capture, discard, master, voices, monitor }
    enum Tab: String, CaseIterable { case sound = "Sound", output = "Output & latency", capture = "Capture" }
    enum Preset: String, CaseIterable {
        case flat = "Flat", warm = "Warm", clarity = "Clarity"
        var gains: PaulaStudioEQ {
            switch self {
            case .flat: return .init()
            case .warm: return .init(bass: 3, middle: 0, treble: -2)
            case .clarity: return .init(bass: -1, middle: 2, treble: 2)
            }
        }
    }
    @ObservedObject var model: PaulaStudioModel
    let send: (Action) -> Void
    @State private var tab = Tab.sound

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("PAULA HD").font(.system(.headline, design: .monospaced)).bold().foregroundColor(.cyan)
                Text(model.renderer).font(.callout).lineLimit(1)
                Spacer()
                Button("Live Studio…") { send(.monitor) }
                    .help("Return to the game with the spectrum and meters visible.")
            }
            Picker("Paula HD controls", selection: $tab) {
                ForEach(Tab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.segmented).labelsHidden()
            switch tab {
            case .sound: sound.disabled(model.recording)
            case .output: output.disabled(model.recording)
            case .capture: capture
            }
            Spacer(minLength: 0)
            Text(model.recording ? "Capture armed. Return to the game to record. Pause to stop." : model.status)
                .font(.caption).foregroundColor(.secondary).lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.25)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.cyan.opacity(0.3)))
        .preferredColorScheme(.dark)
    }

    private var sound: some View {
        VStack(spacing: 8) {
            HStack {
                Button("Original stereo") { send(.original) }
                Button("Spatial 3D · Headphones…") { send(.spatial) }
                Spacer()
                Button("Apply Digital HD") { send(.eq) }.buttonStyle(.borderedProminent)
                    .disabled(!model.eq.valid)
            }
            HStack {
                Text("DIGITAL HD  /  EQ").font(.system(.caption, design: .monospaced)).foregroundColor(.cyan)
                Spacer()
                ForEach(Preset.allCases, id: \.self) { p in
                    Button(p.rawValue) { model.eq = p.gains }
                        .help("Load the EQ values, then choose Apply Digital HD.")
                }
            }
            band("Bass", $model.eq.bass)
            band("Mid", $model.eq.middle)
            band("Treble", $model.eq.treble)
        }
    }
    private func band(_ name: String, _ gain: Binding<Float>) -> some View {
        HStack {
            Text(name).frame(width: 56, alignment: .leading)
            Slider(value: gain, in: -12...12, step: 0.5).accessibilityLabel(name)
            Text(String(format: "%+.1f dB", gain.wrappedValue))
                .font(.system(.body, design: .monospaced)).frame(width: 82, alignment: .trailing)
        }
    }
    private var output: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Picker("Device", selection: $model.selectedOutput) {
                    Text("System default").tag(UInt32(0))
                    ForEach(model.outputDevices) { d in Text(d.name).lineLimit(1).tag(d.id) }
                }.frame(maxWidth: .infinity)
                Button("Refresh") { send(.refresh) }
            }
            Picker("Buffer", selection: $model.bufferProfile) {
                ForEach(PaulaBufferProfile.allCases, id: \.rawValue) { p in Text(p.title).tag(p) }
            }
            if let b = model.bufferReading {
                Text("Active buffer  ·  " + b.profile.title + String(format: "  ·  %.1f ms target", Double(b.targetFrames) / 48))
                    .font(.callout)
            }
            Text("Output and buffer apply to this session. Ultra Low Latency is experimental.")
                .font(.caption).foregroundColor(.secondary)
            Button("Apply output & buffer") { send(.output) }.buttonStyle(.borderedProminent)
        }
    }
    private var capture: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Button(model.recording ? "Stop capture" : "Arm capture") { send(.capture) }
                    .disabled(model.canExport)
                Text(String(format: "%.2f / 30 s", Double(model.frames) / 48000)).monospacedDigit()
                Spacer()
                Toggle("Include four chip voices", isOn: $model.captureVoices)
                    .disabled(model.recording || model.canExport)
            }
            Picker("Master export", selection: $model.masterFormat) {
                ForEach(PaulaMasterFormat.allCases, id: \.rawValue) { f in Text(f.rawValue).tag(f) }
            }
            Toggle("Studio mastering for export", isOn: $model.enhanceMaster)
                .disabled(model.masterFormat == .original)
            HStack {
                Button("Export FLAC…") { send(.master) }.disabled(!model.canExport)
                Button("Export four voices…") { send(.voices) }.disabled(!model.canExportVoices)
                Spacer()
                Button("Discard") { send(.discard) }.disabled(model.recording || !model.canExport)
            }
            Text("Private capture uses original PCM before EQ and spatial processing.").font(.caption)
        }
    }
    static func host(model: PaulaStudioModel, send: @escaping (Action) -> Void) -> NSView {
        let v = NSHostingView(rootView: Self(model: model, send: send))
        v.identifier = NSUserInterfaceItemIdentifier("Lotus.PaulaHD")
        v.translatesAutoresizingMaskIntoConstraints = false
        v.heightAnchor.constraint(equalToConstant: 326).isActive = true
        return v
    }
}
#endif
