import Cocoa
import Metal
import MetalKit
import GameController
import QuartzCore
#if PAULA_HD_RC2
import SwiftUI
#endif

private let w=320, h=200, rgbaBytes=320*200*4
enum Controls {
    static func key(_ code:UInt16)->UInt32 {
        switch code {case 123,0:return 1;case 124,2:return 2;case 126,13:return 4;case 125,1:return 8;case 49,36:return 16;default:return 0}
    }
    static func axes(x:Float,y:Float,fire:Bool)->UInt32 {
        var v:UInt32=fire ? 16:0
        if x < -0.4 {v|=1};if x > 0.4 {v|=2};if y > 0.4 {v|=4};if y < -0.4 {v|=8}
        return v
    }
    static func combine(_ a:UInt32,_ b:UInt32)->UInt32 {
        var v=(a|b)&31
        if v&3==3 {v &= ~UInt32(3)}
        if v&12==12 {v &= ~UInt32(12)}
        return v
    }
    static func controller(_ c:GCController)->UInt32 {
        guard let g=c.extendedGamepad else{return 0}
        let fire=g.buttonA.isPressed||g.buttonX.isPressed||g.rightTrigger.isPressed
        return combine(axes(x:g.dpad.xAxis.value,y:g.dpad.yAxis.value,fire:fire),axes(x:g.leftThumbstick.xAxis.value,y:g.leftThumbstick.yAxis.value,fire:false))
    }
    static func selfTest() {
        precondition(key(123)==1&&key(124)==2&&key(126)==4&&key(125)==8&&key(49)==16)
        precondition(key(0)==1&&key(2)==2&&key(13)==4&&key(1)==8&&key(36)==16)
        precondition(axes(x:0.39,y:-0.39,fire:false)==0)
        precondition(axes(x:-0.8,y:0.9,fire:true)==21)
        precondition(combine(1,2)==0&&combine(4,8|16)==16)
        print("PASS: keyboard map, joystick thresholds, diagonal, Fire and opposite-direction neutralization")
    }
}
final class GameView:MTKView {
    var pressed=Set<UInt16>()
    var pauseAction:(()->Void)?
    var quickSettingsAction:(()->Void)?
    var keyboard:UInt32 {pressed.reduce(0){$0|Controls.key($1)}}
    override var acceptsFirstResponder:Bool {true}
    override func keyDown(with event:NSEvent) {
        if event.keyCode==53 {if !event.isARepeat {pauseAction?()};return}
        if event.keyCode==122 {if !event.isARepeat {quickSettingsAction?()};return}
        // A held key cleared on pause/focus change cannot re-enter the guest via auto-repeat.
        if Controls.key(event.keyCode) != 0 {if !event.isARepeat{pressed.insert(event.keyCode)}} else {super.keyDown(with:event)}
    }
    override func keyUp(with event:NSEvent) {
        if Controls.key(event.keyCode) != 0 {pressed.remove(event.keyCode)} else {super.keyUp(with:event)}
    }
}
private enum PreviewBuild {
    // Integration candidate: never share settings or an update channel with stable.
    #if LOTUS_FAITHFUL
    static let updatesAllowed=false
    static let preferencesSuite="com.retroshoppt.ultimatelotus2.faithful.configuration"
    #else
    static let updatesAllowed=true
    static let preferencesSuite="com.retroshoppt.ultimatelotus2.progressive.configuration"
    #endif
    #if LOTUS_FAITHFUL
    static let version="Faithful Lab · 693b70d"
    static let hybridAvailable=false
    #elseif LOTUS_HYBRID_PREVIEW
    static let version="0.39 Hybrid — Qualification"
    static let hybridAvailable=true
    #else
    static let version="0.39 DS01 — Monica HD Engine"
    static let hybridAvailable=false
    #endif
}
#if LOTUS_NC_BENCH
// Never format a log line on the Metal callback or inside a measured step.
private final class NCStageTrace: @unchecked Sendable {
    private let lock=NSLock()
    private var shown=[(UInt64,Double,Double,Double)]()
    private var flow=[(UInt64,Double,Double,Double,Double)]()
    private var draws=[(UInt64,Double,Double,Double)]()
    private var missedDrawRecords=0
    init() {
        draws.reserveCapacity(15300)
        shown.reserveCapacity(15300)
        flow.reserveCapacity(15300)
    }
    func presented(_ field:UInt64,_ port:Double,_ submit:Double,_ end:Double) {
        lock.lock()
        if shown.count<15300 { shown.append((field,port,submit,end)) }
        lock.unlock()
    }
    // Packet acceptance and dump both run on the main queue.
    func accept(_ p:FramePacket,_ now:Double) {
        if flow.count<15300 { flow.append((p.status.frame,p.ncQueued,p.portTime,p.ncReady,now)) }
    }
    // Main queue only. Keep the first successful submission for each upload.
    func draw(_ field:UInt64,_ start:Double,_ acquired:Double,_ submitted:Double) {
        if draws.count<15300 { draws.append((field,start,acquired,submitted)) }
        else { missedDrawRecords+=1 }
    }
    func dump() {
        lock.lock()
        let rows=shown
        lock.unlock()
        for (f,q,p,r,a) in flow {
            print("NC_FLOW field=\(f) queued=\(q) port=\(p) ready=\(r) accepted=\(a)")
        }
        print("NC_DRAW_TOTAL count=\(draws.count) overflow=\(missedDrawRecords)")
        for (f,b,a,s) in draws {
            print("NC_DRAW field=\(f) begin=\(b) acquired=\(a) submitted=\(s)")
        }
        for (f,p,s,e) in rows {
            print("NC_PRESENT field=\(f) port=\(p) submit=\(s) end=\(e)")
        }
    }
}
#endif
struct FramePacket {
    #if LOTUS_NC_BENCH
    var portTime:CFTimeInterval=0,ncQueued:CFTimeInterval=0,ncReady:CFTimeInterval=0
    #endif
    var status=LotusPreviewStatus()
    var rgba:Data?
    var pcm:[Int16]=[]
    var raw4:[Float]=[]
    var raw4Failed=false
    #if PAULA_HD_RC2
    var studioReading:PaulaStudioReading?
    #endif
    var audioStatus=LotusAudioStatus()
    var pcmHash:UInt64=0
    var epoch:UInt64=0
    var inputFlags:UInt32=0
    var nativeCount:UInt64=0
    var neoRetired:UInt64=0
    var fetchedCount:UInt64=0
    var error:String?
}
final class PreviewApp:NSObject,NSApplicationDelegate,NSWindowDelegate,MTKViewDelegate {
    private let history=LotusInputHistory()
    var restoreOnOpen:LotusCheckpoint?
    private var restarting=false
    private var activeChoice:LotusLaunchChoice { .init(activeEngine,activeVideo) }
    private func restartError(_ error:Error,parent:NSWindow){
        let alert=NSAlert(error:error)
        alert.beginSheetModal(for:parent)
    }
    private func checkpoint()throws->LotusCheckpoint {
        try worker.sync {try history.save(activeEngine,activeVideo)}
    }
    @objc private func saveRace(){
        guard backupActionsAllowed else{return}
        if !paused{togglePause()}
        do{
            let entry=try checkpoint()
            backupNotice("Race checkpoint saved","\(activeChoice.summary) · \(entry.mark.frame) fields. Restore via Save & Backup → Resume Race Checkpoint…")
        }catch{restartError(error,parent:window)}
    }
    @objc private func resumeRace(){
        guard backupActionsAllowed else{return}
        if !paused{togglePause()}
        let folder=LotusCheckpoint.folder
        guard FileManager.default.fileExists(atPath:folder.path) else{backupNotice("No checkpoints","Choose Save Race Checkpoint first.");return}
        let picker=NSOpenPanel()
        picker.directoryURL=folder;picker.allowsMultipleSelection=false;picker.canChooseDirectories=false
        picker.title="Resume Race Checkpoint"
        picker.beginSheetModal(for:window){[weak self] result in
            guard let self=self,result == .OK,let url=picker.url,!self.closing else{return}
            do{
                let entry=try LotusCheckpoint.read(url)
                guard try LotusCheckpoint.find(entry.id).standardizedFileURL==url.standardizedFileURL,
                      entry.engine.available(hybrid:PreviewBuild.hybridAvailable,neo:AmigaCPUEngine.neoLinked)
                else{throw LotusCheckpoint.Failure.invalid}
                let a=NSAlert()
                a.messageText="Restart and replay this checkpoint?"
                a.informativeText=entry.engine.title+" · "+entry.video.shortName+" · "+String(entry.mark.frame)+" fields. This replaces the current race. Unsaved progress will be lost. Reconstruction can take several minutes."
                a.addButton(withTitle:"Cancel")
                a.addButton(withTitle:"Resume Race")
                a.beginSheetModal(for:self.window){[weak self] answer in
                    guard let self=self,answer == .alertSecondButtonReturn else{return}
                    self.relaunch(parent:self.window,save:false,restore:entry)
                }
            }catch{self.restartError(error,parent:self.window)}
        }
    }
    private func offerRestart(){
        guard ready,!closing,!restarting,!smoke,!audioSmoke,
              let parent=configurationPanel?.window ?? window,parent.attachedSheet==nil else{return}
        let target=LotusLaunchChoice(configuration)
        guard target != activeChoice else{return}
        if !paused{togglePause()}
        guard defaults.synchronize(),LotusLaunchChoice(AmigaGameConfiguration.load(defaults))==target else{
            restartError(CocoaError(.fileWriteUnknown),parent:parent);return
        }
        let t=LotusRestartText(LotusInterfacePreferences.language(defaults))
        let a=NSAlert()
        a.messageText=t.title
        a.informativeText=activeChoice.summary+"\n→ "+target.summary+"\n\n"+t.warning
        a.addButton(withTitle:t.later).keyEquivalent="\r"
        a.addButton(withTitle:t.now).keyEquivalent=""
        let save=NSButton(checkboxWithTitle:t.save,target:nil,action:nil)
        save.sizeToFit();save.state = .on;a.accessoryView=save
        a.beginSheetModal(for:parent){[weak self,weak parent] answer in
            guard let self=self,let parent=parent,answer == .alertSecondButtonReturn,
                  LotusLaunchChoice(self.configuration)==target else{return}
            self.relaunch(parent:parent,save:save.state == .on,restore:nil)
        }
    }
    private func relaunch(parent:NSWindow,save:Bool,restore:LotusCheckpoint?){
        guard ready,paused,!closing,!restarting,!smoke,!audioSmoke else{return}
        do{
            let launcher=try LotusRelaunch.prepare(bundle:Bundle.main.bundleURL,restore:restore?.id)
            if save{_=try checkpoint()}
            if restore==nil {
                configuration.save(defaults)
                guard defaults.synchronize(),LotusLaunchChoice(AmigaGameConfiguration.load(defaults))==LotusLaunchChoice(configuration)
                else{throw CocoaError(.fileWriteUnknown)}
            }
            _=try writeSettingsBackup(onlyIfChanged:true)
            try launcher.run()
            restarting=true
            NSApp.terminate(nil)
        }catch{restartError(error,parent:parent)}
    }
    private let worker=DispatchQueue(label:"lotus.preview.engine",qos:.userInitiated)
    #if LOTUS_FAITHFUL
    private let fullRace=CommandLine.arguments.contains("--full-race")
    private let finishStage=CommandLine.arguments.contains("--finish-stage")
    private var stage=LotusStage()
    private var stageInput:UInt32=0
    private var stageHash:UInt64=14695981039346656037
    #endif
    private var raceLimit:UInt64 {
        #if LOTUS_FAITHFUL
        if finishStage{return UInt64(LOTUS_STAGE_FIELDS)}
        if fullRace{return UInt64(lotus_soak_fields(activeVideo == .ntsc ? 1:0))}
        #endif
        return activeVideo == .ntsc ? 3600:3122
    }
    private let presenter:Presenter,smoke:Bool,audioSmoke:Bool,raceSmoke:Bool,initialPath:String?
    private weak var settingsGear: NSButton?
    private weak var settingsMenuItem: NSMenuItem?
    private var settingsCommand: String {
        InterfaceDesignStudio.settingsTitle(LotusInterfacePreferences.language(defaults).rawValue, command:true)
    }
    private func refreshSettingsCommand() {
        settingsGear?.title = settingsCommand
        settingsMenuItem?.title = settingsCommand
    }
    private let activeEngine:AmigaCPUEngine,defaults:UserDefaults
    private let startFullscreen:Bool,fullscreenSmoke:Bool,displaySmoke:Bool
    private let activeVideo:AmigaVideoStandard
    private var fpsMeter=AmigaFPSMeter(),fpsSamples=0
    #if LOTUS_NC_BENCH
    private let ncTrace=NCStageTrace()
    private var ncPending:(UInt64,CFTimeInterval)?
    #endif
    private var neoMeter=NEOFrameRateMeter()
    private var neoRasterSample:(time:Double,count:UInt64)?
    private var recentFPS=[(Double,Double)]()
    private var fpsLabel:NSTextField!,fpsMenu:NSMenuItem?
    private var chromeViews=[NSView](),windowedConstraints=[NSLayoutConstraint](),fullscreenConstraints=[NSLayoutConstraint]()
    private var gameOnly=false,fullscreenTestFinishing=false
    private var configuration:AmigaGameConfiguration
    private var configurationPanel:AmigaConfigurationWindow?
    private var studioVisualScope:UUID?
    private var studioAudioEditor:UUID?
    private var manualViewer:LotusManualWindow?
    private var quickOverlay:InterfaceQuickOverlay?
    private let pauseOverlay=InterfacePauseOverlay(frame:.zero)
    private var pauseState=InterfacePauseState()
    // One guest per process in the current compatibility host.
    private let pauseGeneration:UInt64=1
    private var quickSession:InterfaceOverlaySession?
    private var interfaceHost=LotusInterfaceSession()
    private var quickHostOverlay:LotusInterfaceSession.Overlay?
    private var attractCapture=LotusAttractCapture()
    private var studioReturnGate=InterfaceReturnGate()
    private var mappingPanel:AmigaControllerMappingWindow?
    private var controllerProfiles=AmigaControllerProfiles()
    private var stickSession = AmigaStickSession()
    private var gcStickStates: [String:(AmigaAxisPair,UInt32)] = [:]
    private var smartRouting = AmigaSmartRouting()
    private var gcTokens = AmigaConnectionTokens<ObjectIdentifier>()
    private var retainedPads: [GCController] = []
    private var hidDescriptions: [(id: UInt64, model: String, connection: String, name: String)] = []
    private var inputRuntime=[AmigaControllerRuntime(),AmigaControllerRuntime()]
    private var resumeAfterConfiguration=false
    private var pictureLabel:NSTextField?
    private var classicMode=false,hidAvailable=false,swapPorts=false,fireUsage:UInt32=0
    private var raceInputs:UInt32=0
    private var audio:HostPCMOutput?,audioError:String?
    private var audioBackend="Original"
    // Serialized emulation-worker diagnostic, never a capture of game samples.
    private var diagnosticPCMHash:UInt64=1469598103934665603
    private var raw4Active=false
    private var studioOwnsRaw4=false
    private var raw4Levels:String?
    private var outputSelectionForSession:UInt32?{
        #if PAULA_HD_RC2
        return selectedPaulaOutput
        #else
        return nil
        #endif
    }
    private var bufferProfileForSession:String{
        #if PAULA_HD_RC2
        return selectedBufferProfile.rawValue
        #else
        return "classic"
        #endif
    }
    private var originalAudioItem:NSMenuItem?,spatialAudioItem:NSMenuItem?
    private var spatialSmoke:Bool { ProcessInfo.processInfo.arguments.contains("--spatial-audio-smoke-test") }
    private var studioSmoke:Bool { ProcessInfo.processInfo.arguments.contains("--studio-audio-smoke-test") }
    #if PAULA_HD_RC2
    private let studioModel=PaulaStudioModel()
    private let studioCapture=PaulaStudioCapture()
    private var studioPanel:NSPanel?
    private var studioExportInFlight=false
    private var selectedPaulaOutput:UInt32?
    private var selectedBufferProfile:PaulaBufferProfile = .classic
    private var lastRouteReading:Double=0
    private lazy var guestClock = PaulaAVTimeline(cpuHz:UInt32(activeVideo.cpuHz),
        fieldCycles:UInt32(activeVideo.frameCycles),videoTick:8)
    private var lastVoiceReading:Double = -.infinity
    private var studioRouteReadings=0
    // Monitor and its epoch belong exclusively to the emulation worker.
    private var studioMonitor:PaulaStudioMonitor?
    private var studioMonitorEpoch:UInt64?
    private var studioReadings=0
    private var studioSmokeHash:UInt64=1469598103934665603
    private var studioSmokeSamples=0
    #endif
    private var epoch:UInt64=0,lastStepTime:Double=0,smokePaused=false
    private var window:NSWindow!, game:GameView!, statusLabel:NSTextField!, timer:LotusTickSource?
    private var motionRendering=false
    private var d10Governor=DisplayD10Governor()
    private var d10DrawTiming=DisplayD10Timing(),d10WorkerTiming=DisplayD10Timing(),d10HandoffTiming=DisplayD10Timing()
    private var drawableTiming=DisplayD10Timing(),encodeTiming=DisplayD10Timing()
    private let adaptiveDrawables=ProcessInfo.processInfo.environment["LOTUS_ADAPTIVE_DRAWABLES"]=="1"
    private var d10Requested=false
    private let qualifyDisplay = CommandLine.arguments.contains("--display-evidence")
    private var qualification = DisplayQualification()
    private var measureHostTiming: Bool { d10Governor.enabled || qualifyDisplay }
    private var busy=false,paused=false,ready=false,closing=false
    private var status=LotusPreviewStatus()
    private var dashboardNativeCounts:(native:UInt64,fetched:UInt64)?
    private var draws=0,renderErrors=0
    #if LOTUS_SPARKLE
    private lazy var sparkle=UltimateSparkleUpdates(settings:defaults)
    private var downloadsMenu:NSMenuItem?,betaMenu:NSMenuItem?
    #endif
    private var updateMenu:NSMenuItem?,autoUpdateMenu:NSMenuItem?,updateInFlight=false
    private let updateURL=URL(string:"https://raw.githubusercontent.com/RetroShopPT/Lotus2Recomp/main/updates/stable.json")!
    private let sourceURL=URL(string:"https://github.com/RetroShopPT/Lotus2Recomp")!
    private var autoUpdateEnabled:Bool{defaults.object(forKey:"CheckSourceUpdates") as? Bool ?? true}
    init(presenter:Presenter,path:String?,smoke:Bool,audioSmoke:Bool,raceSmoke:Bool,configuration:AmigaGameConfiguration,activeEngine:AmigaCPUEngine,defaults:UserDefaults,startFullscreen:Bool=false,fullscreenSmoke:Bool=false,displaySmoke:Bool=false){
        self.presenter=presenter;initialPath=path;self.smoke=smoke;self.audioSmoke=audioSmoke;self.raceSmoke=raceSmoke
        self.configuration=configuration;self.activeEngine=activeEngine;self.defaults=defaults;self.startFullscreen=startFullscreen;self.fullscreenSmoke=fullscreenSmoke;self.displaySmoke=displaySmoke;self.activeVideo=configuration.video
        if !smoke && !audioSmoke {controllerProfiles=AmigaControllerProfiles.load(defaults)}
    }
    func applicationDidFinishLaunching(_ notification:Notification) {
        let root=NSView()
        let frame = NSRect(x:0,y:0,width:960,height:680)
        if qualifyDisplay {
            let panel = NSPanel(contentRect:frame, styleMask:[.titled,.nonactivatingPanel], backing:.buffered, defer:false)
            panel.hidesOnDeactivate = false
            window = panel
        } else {
            window=NSWindow(contentRect:frame,styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
        }
        window.title="Ultimate Lotus 2 for Mac — \(PreviewBuild.version)"
        AmigaDemosceneTheme.apply(window)
        window.minSize=NSSize(width:840,height:440);window.center();window.delegate=self
        window.collectionBehavior.insert(.fullScreenPrimary)
        let header=NSTextField(labelWithString:"ULTIMATE LOTUS 2  //  MAC")
        AmigaDemosceneTheme.heading(header,size:26)
        let stripe=AmigaDemosceneTheme.rule()
        let buildLabel=NSTextField(labelWithString:"AMIGA RECOMP KIT   /   \(PreviewBuild.version.uppercased())   /   ARM64 • METAL")
        AmigaDemosceneTheme.eyebrow(buildLabel)
        statusLabel=NSTextField(labelWithString:"A carregar o motor de investigação…")
        statusLabel.font=NSFont.monospacedSystemFont(ofSize:11,weight:.regular)
        statusLabel.lineBreakMode = .byTruncatingTail
        statusLabel.textColor=AmigaDemosceneTheme.cyan
        let help=NSTextField(labelWithString:"Setas / WASD • Espaço / Enter = Fire • Esc = Pausa • F1 = Quick Settings • ⌘, = Studio")
        help.font=NSFont.systemFont(ofSize:12);help.textColor = .secondaryLabelColor
        game=GameView(frame:.zero,device:presenter.device)
        let d7env=ProcessInfo.processInfo.environment, d7=configuration.displayOptions
        // Read saved settings once; changing the Studio settings is deferred to
        // the next launch, avoiding a live drawable-format transition.
        func flag(_ key:String,_ fallback:Bool)->Bool {
            switch d7env[key] {case "1":return true;case "0":return false;default:return fallback}
        }
        d10Requested=flag("LOTUS_D10_REALTIME_PROTECTION",d7.d10RealtimeProtection)
        presenter.d7Settings=DisplayD7Settings(edrRequested:flag("LOTUS_D7_EDR",d7.d7EDR),bloom:Float(d7env["LOTUS_D7_BLOOM"] ?? "") ?? Float(d7.d7Bloom),pacing:flag("LOTUS_D7_PACING",d7.d7Pacing),motion:flag("LOTUS_D7_MOTION",d7.d7Motion),radius:Int(d7env["LOTUS_D7_RADIUS"] ?? "") ?? d7.d7Radius,halfBloom:flag("LOTUS_D8_HALF_BLOOM",d7.d8HalfBloom),reuseScratch:flag("LOTUS_D8_REUSE_SCRATCH",d7.d8ReuseScratch),adaptiveBloom:flag("LOTUS_D9_ADAPTIVE_BLOOM",d7.d9AdaptiveBloom),directEDR:flag("LOTUS_D12_DIRECT_EDR",d7.d12DirectEDR)).normalized
        if let path=d7env["LOTUS_D8_MASK"],!path.isEmpty{
            do{presenter.d8Mask=try DisplayD8MaskFile.load(url:URL(fileURLWithPath:path))}
            catch{print("D8_MASK_FALLBACK: invalid/unreadable file; procedural mask retained")}
        }
        presenter.d8MaskRotated=d7env["LOTUS_D8_MASK_ROTATE"]=="1"
        game.colorPixelFormat = .bgra8Unorm;game.clearColor=MTLClearColorMake(0,0,0,1)
        game.isPaused=true;game.enableSetNeedsDisplay=true;game.delegate=self
        game.pauseAction={[weak self] in self?.pauseButton()}
        game.quickSettingsAction={[weak self] in self?.toggleQuickSettings()}
        let settingsButton=NSButton(title:settingsCommand,target:self,action:#selector(showConfiguration))
        settingsGear=settingsButton
        settingsButton.image=NSImage(systemSymbolName:"gearshape",accessibilityDescription:nil)
        settingsButton.imagePosition = .imageLeading
        let fullScreen=NSButton(title:"Full Screen",target:self,action:#selector(toggleFullScreen))
        let pause=NSButton(title:"Pause / Resume",target:self,action:#selector(pauseButton))
        let engine=NSTextField(labelWithString:activeEngine.title);engine.font=NSFont.systemFont(ofSize:12,weight:.medium)
        let picture=NSTextField(labelWithString:presenter.mode.name);picture.font=NSFont.systemFont(ofSize:12)
        picture.textColor = .secondaryLabelColor;pictureLabel=picture
        let toolbar=NSStackView(views:[settingsButton,fullScreen,pause,engine,picture])
        toolbar.orientation = .horizontal;toolbar.alignment = .centerY;toolbar.spacing=8
        toolbar.distribution = .fill
        chromeViews=[header,buildLabel,stripe,toolbar,statusLabel!,help]
        for v in chromeViews+[game!] {v.translatesAutoresizingMaskIntoConstraints=false;root.addSubview(v)}
        windowedConstraints=[
            header.leadingAnchor.constraint(equalTo:root.leadingAnchor,constant:20),header.trailingAnchor.constraint(equalTo:root.trailingAnchor,constant:-20),header.topAnchor.constraint(equalTo:root.topAnchor,constant:16),
            toolbar.leadingAnchor.constraint(equalTo:header.leadingAnchor),toolbar.trailingAnchor.constraint(lessThanOrEqualTo:header.trailingAnchor),buildLabel.leadingAnchor.constraint(equalTo:header.leadingAnchor),buildLabel.trailingAnchor.constraint(equalTo:header.trailingAnchor),buildLabel.topAnchor.constraint(equalTo:header.bottomAnchor,constant:4),
            stripe.leadingAnchor.constraint(equalTo:header.leadingAnchor),stripe.trailingAnchor.constraint(equalTo:header.trailingAnchor),stripe.topAnchor.constraint(equalTo:buildLabel.bottomAnchor,constant:9),
            toolbar.topAnchor.constraint(equalTo:stripe.bottomAnchor,constant:10),
            game.leadingAnchor.constraint(equalTo:root.leadingAnchor,constant:16),game.trailingAnchor.constraint(equalTo:root.trailingAnchor,constant:-16),game.topAnchor.constraint(equalTo:toolbar.bottomAnchor,constant:10),
            statusLabel.leadingAnchor.constraint(equalTo:header.leadingAnchor),statusLabel.trailingAnchor.constraint(equalTo:header.trailingAnchor),statusLabel.topAnchor.constraint(equalTo:game.bottomAnchor,constant:12),
            help.leadingAnchor.constraint(equalTo:header.leadingAnchor),help.trailingAnchor.constraint(equalTo:header.trailingAnchor),help.topAnchor.constraint(equalTo:statusLabel.bottomAnchor,constant:8),help.bottomAnchor.constraint(equalTo:root.bottomAnchor,constant:-14)
        ]
        fullscreenConstraints=[
            game.leadingAnchor.constraint(equalTo:root.leadingAnchor),game.trailingAnchor.constraint(equalTo:root.trailingAnchor),
            game.topAnchor.constraint(equalTo:root.topAnchor),game.bottomAnchor.constraint(equalTo:root.bottomAnchor)
        ]
        NSLayoutConstraint.activate(windowedConstraints)
        let fps=NSTextField(labelWithString:"  Render — FPS  ")
        fps.font=NSFont.monospacedDigitSystemFont(ofSize:13,weight:.medium)
        fps.textColor=AmigaDemosceneTheme.cyan;fps.drawsBackground=true;fps.backgroundColor=NSColor.black.withAlphaComponent(0.75)
        fps.translatesAutoresizingMaskIntoConstraints=false;fps.isHidden=true
        root.addSubview(fps,positioned:.above,relativeTo:game)
        NSLayoutConstraint.activate([fps.topAnchor.constraint(equalTo:game.topAnchor,constant:12),fps.trailingAnchor.constraint(equalTo:game.trailingAnchor,constant:-12)])
        fpsLabel=fps
        pauseOverlay.translatesAutoresizingMaskIntoConstraints=false
        root.addSubview(pauseOverlay,positioned:.above,relativeTo:fps)
        NSLayoutConstraint.activate([
            pauseOverlay.leadingAnchor.constraint(equalTo:game.leadingAnchor),
            pauseOverlay.trailingAnchor.constraint(equalTo:game.trailingAnchor),
            pauseOverlay.topAnchor.constraint(equalTo:game.topAnchor),
            pauseOverlay.bottomAnchor.constraint(equalTo:game.bottomAnchor)])
        installMenu()
        window.contentView=root
        if !smoke && !audioSmoke && PreviewBuild.updatesAllowed{
            #if LOTUS_SPARKLE
            sparkle.deferred=startFullscreen
            sparkle.notice={[weak self] version in self?.updateMenu?.title=version.map{"Update Available — "+$0} ?? "Check for Updates…"}
            sparkle.start(folder:sparkle.selectedFolder()){[weak self] ok in
                if ok{self?.refreshSparkleMenu()}
                else{
                    self?.updateMenu?.title="Choose Updates Folder…"
                    self?.downloadsMenu?.isHidden=true;self?.betaMenu?.isHidden=true
                }
            }
            #else
            if AmigaUpdateCheck.shouldCheck(enabled:autoUpdateEnabled,last:defaults.double(forKey:"LastSourceUpdateCheck"),now:Date().timeIntervalSince1970){checkUpdates(manual:false)}
            #endif
        }
        applyConfiguration(configuration,persist:false)
        if qualifyDisplay {
            window.orderFront(nil)
        } else {
            window.makeKeyAndOrderFront(nil);window.makeFirstResponder(game)
            NSApp.activate(ignoringOtherApps:true)
        }
        if let p=initialPath {open(p)}
        else {
            let panel=NSOpenPanel();panel.canChooseDirectories=false;panel.allowsMultipleSelection=false
            panel.message="Seleciona o ADF Amiga de referência. Os dados não são incluídos na aplicação."
            panel.beginSheetModal(for:window){[weak self] result in
                if result == .OK,let url=panel.url {self?.open(PrivateGameData.resolve(bundled:url)?.path ?? url.path)}
                else {NSApp.terminate(nil)}
            }
        }
    }
    private func installMenu(){
        let main=NSMenu()
        let appItem=NSMenuItem();main.addItem(appItem)
        let menu=NSMenu(title:"Ultimate Lotus 2");appItem.submenu=menu
        let about=NSMenuItem(title:"About Ultimate Lotus 2",action:#selector(showAbout),keyEquivalent:"")
        about.target=self;menu.addItem(about)
        if PreviewBuild.updatesAllowed{
            let check=NSMenuItem(title:"Check for Updates…",action:#selector(checkForUpdates),keyEquivalent:"")
            check.target=self;menu.addItem(check);updateMenu=check
            let auto=NSMenuItem(title:"Automatically Check for Updates",action:#selector(toggleUpdateChecks),keyEquivalent:"")
            auto.target=self;auto.state=autoUpdateEnabled ? .on:.off;menu.addItem(auto);autoUpdateMenu=auto
            #if LOTUS_SPARKLE
            let downloads=NSMenuItem(title:"Install Updates on Quit",action:#selector(toggleUpdateDownloads),keyEquivalent:"")
            downloads.target=self;downloads.state = .on;menu.addItem(downloads);downloadsMenu=downloads
            let beta = NSMenuItem(title: "Include Beta Updates", action: #selector(toggleBetaUpdates), keyEquivalent: "")
            beta.target = self
            beta.isHidden = true
            menu.addItem(beta)
            betaMenu = beta
            let folder=NSMenuItem(title:"Choose Updates Folder…",action:#selector(chooseUpdatesFolder),keyEquivalent:"")
            folder.target=self;menu.addItem(folder)
            #endif
        }
        menu.addItem(.separator())
        let item=NSMenuItem(title:settingsCommand,action:#selector(showConfiguration),keyEquivalent:",")
        settingsMenuItem=item
        item.target=self;menu.addItem(item)
        menu.addItem(.separator());menu.addItem(withTitle:"Quit Ultimate Lotus 2",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let backupItem=NSMenuItem();main.addItem(backupItem);let backup=NSMenu(title:"Save & Backup");backupItem.submenu=backup
        let save=NSMenuItem(title:"Create Settings Backup",action:#selector(createSettingsBackup),keyEquivalent:"")
        save.target=self;backup.addItem(save)
        let restore=NSMenuItem(title:"Restore Settings Backup…",action:#selector(restoreSettingsBackup),keyEquivalent:"")
        restore.target=self;backup.addItem(restore)
        let history=NSMenuItem(title:"Show Backup Folder…",action:#selector(showBackupFolder),keyEquivalent:"")
        history.target=self;backup.addItem(history)
        backup.addItem(.separator())
        let checkpoint=NSMenuItem(title:"Save Race Checkpoint",action:#selector(saveRace),keyEquivalent:"")
        checkpoint.target=self;backup.addItem(checkpoint)
        let resume=NSMenuItem(title:"Resume Race Checkpoint…",action:#selector(resumeRace),keyEquivalent:"")
        resume.target=self;backup.addItem(resume)
        let unavailable=NSMenuItem(title:"Race Save States — not available yet",action:nil,keyEquivalent:"");unavailable.isEnabled=false;backup.addItem(unavailable)
        let viewItem=NSMenuItem();main.addItem(viewItem);let view=NSMenu(title:"View");viewItem.submenu=view
        let full=NSMenuItem(title:"Toggle Full Screen",action:#selector(toggleFullScreen),keyEquivalent:"f")
        full.keyEquivalentModifierMask=[.command,.control];full.target=self;view.addItem(full)
        let quick=NSMenuItem(title:"Quick Settings…",action:#selector(toggleQuickSettings),keyEquivalent:"o")
        quick.keyEquivalentModifierMask=[.command,.control];quick.target=self;view.addItem(quick)
        view.addItem(Self.monicaMenuItem(target:self))
        let fps=NSMenuItem(title:"Show FPS Counter",action:#selector(toggleFPSCounter),keyEquivalent:"")
        fps.target=self;fps.state=configuration.fpsVisible ? .on:.off;view.addItem(fps);fpsMenu=fps
        #if PAULA_HD_RC2
        let audioItem=NSMenuItem();main.addItem(audioItem);let audioMenu=NSMenu(title:"Audio");audioItem.submenu=audioMenu
        let original=NSMenuItem(title:"Original stereo (paused)",action:#selector(selectPaulaProfile(_:)),keyEquivalent:"")
        original.tag=0;original.target=self;original.state = .on;audioMenu.addItem(original);originalAudioItem=original
        let spatial=NSMenuItem(title:"Paula Spatial 3D — headphones (paused)",action:#selector(selectPaulaProfile(_:)),keyEquivalent:"")
        spatial.tag=1;spatial.target=self;audioMenu.addItem(spatial);spatialAudioItem=spatial
        audioMenu.addItem(.separator())
        let studio=NSMenuItem(title:"Paula HD Engine — Studio…",action:#selector(openPaulaStudio),keyEquivalent:"")
        studio.target=self;audioMenu.addItem(studio)
        #endif
        let helpItem=NSMenuItem();main.addItem(helpItem);let help=NSMenu(title:"Help");helpItem.submenu=help
        let manual=NSMenuItem(title:"User Manual…",action:#selector(openUserManual),keyEquivalent:"")
        manual.target=self;help.addItem(manual)
        NSApp.mainMenu=main;NSApp.helpMenu=help
    }
    private func refreshAudioMenu(){
        originalAudioItem?.state=(raw4Active || audio?.digitalActive==true) ? .off:.on
        spatialAudioItem?.state=raw4Active ? .on:.off
        #if PAULA_HD_RC2
        studioModel.renderer=audio?.rendererName ?? "Unavailable"
        #endif
    }
    @objc private func selectPaulaProfile(_ sender:NSMenuItem){
        changePaulaProfile(spatial:sender.tag==1)
    }
    private func changePaulaProfile(spatial:Bool,fromAudioPage:Bool=false){
        guard ready,paused,!busy,!closing,!smoke,!audioSmoke,window.attachedSheet==nil,
              (configurationPanel==nil || (fromAudioPage && configurationPanel?.audioPageActive==true)),
              quickOverlay==nil,manualViewer==nil,mappingPanel==nil else {
            statusLabel?.stringValue="Pause the game and close Studio before changing audio.";return
        }
        #if PAULA_HD_RC2
        guard studioCapture.state != .recording,!studioExportInFlight else{studioModel.status="Finish capture or export before switching audio profiles.";return}
        #endif
        guard spatial != raw4Active || audio == nil || (!spatial && audio?.digitalActive==true) else{return}
        if spatial {
            guard audioBackend=="ARK Original" else {statusLabel.stringValue="Spatial requires the shared ARK audio build.";return}
            let confirm=NSAlert();confirm.messageText="Paula Spatial 3D"
            confirm.informativeText="Use stereo headphones. This experimental mode spatializes four chip voices, not actual game-world objects. It does not change the system output device. Audio restarts while the game stays paused."
            confirm.addButton(withTitle:"Enable");confirm.addButton(withTitle:"Cancel")
            guard confirm.runModal() == .alertFirstButtonReturn,ready,paused,!busy,!closing else{return}
            guard worker.sync(execute:{lotus_preview_audio_raw4_start() != 0}) else{statusLabel.stringValue="Paula RAW4 monitor unavailable.";return}
            raw4Active=true
        } else {
            worker.sync{lotus_preview_audio_raw4_stop()};raw4Active=false;raw4Levels=nil
        }
        audio?.shutdown();audio=nil
        do {
            audio=try HostPCMOutput(muted:configuration.muted,ntsc:activeVideo == .ntsc,spatial:spatial,outputID:outputSelectionForSession,bufferProfile:bufferProfileForSession)
            audio?.setVolume(configuration.volume,muted:configuration.muted)
            audio?.suspend();audioError=nil
            statusLabel.stringValue="Audio: "+(audio?.rendererName ?? "Unavailable")+" — Esc to resume"
        } catch {fallbackToOriginal("Spatial output unavailable: "+String(describing:error))}
        refreshAudioMenu()
    }
    private func fallbackToOriginal(_ reason:String){
        audio?.shutdown();audio=nil
        if raw4Active {
            #if PAULA_HD_RC2
            if studioCapture.state == .recording && studioCapture.includesRaw4{studioCapture.invalidate();syncStudioCapture()}
            #endif
            worker.sync{lotus_preview_audio_raw4_stop()};raw4Active=false
        }
        raw4Levels=nil;audioError=reason
        #if PAULA_HD_RC2
        selectedPaulaOutput=nil;studioModel.selectedOutput=0
        selectedBufferProfile = .classic;studioModel.bufferProfile = .classic
        #endif
        refreshAudioMenu()
        // Automated qualification must not claim success after a fallback.
        if spatialSmoke || studioSmoke{print("AUDIO_ENHANCED_FAIL "+reason);fflush(stdout);exit(5)}
        do {
            audio=try HostPCMOutput(muted:configuration.muted||audioSmoke,ntsc:activeVideo == .ntsc)
            audio?.setVolume(configuration.volume,muted:configuration.muted||audioSmoke)
            if paused{audio?.suspend()}
        }catch{audioError=reason+"; Original restart failed: "+String(describing:error)}
        statusLabel?.stringValue=audio == nil ? "Audio unavailable":reason+" — Original restored"
        refreshAudioMenu()
        #if PAULA_HD_RC2
        studioModel.status=statusLabel?.stringValue ?? reason
        #endif
    }
    #if PAULA_HD_RC2
    @objc private func openPaulaStudio(){
        if let panel=configurationPanel, panel.window?.attachedSheet==nil {
            panel.openHostPage(3);panel.window?.makeKeyAndOrderFront(nil);return
        }
        guard ready,!closing,!smoke,!audioSmoke,configurationPanel==nil,quickOverlay==nil,
              manualViewer==nil,mappingPanel==nil,window.attachedSheet==nil else{return}
        if let p=studioPanel{
            if !p.isVisible{studioModel.reading=nil;refreshPaulaOutputs()}
            p.makeKeyAndOrderFront(nil);return
        }
        let p=NSPanel(contentRect:NSRect(x:0,y:0,width:680,height:660),
                      styleMask:[.titled,.closable,.resizable,.utilityWindow],backing:.buffered,defer:false)
        p.collectionBehavior.insert(.fullScreenAuxiliary)
        p.title="Paula HD Engine — Studio RC7";p.isReleasedWhenClosed=false
        p.isFloatingPanel=true;p.hidesOnDeactivate=false
        p.contentViewController=NSHostingController(rootView:PaulaStudioView(model:studioModel,
            apply:{[weak self] in self?.applyPaulaEQ()},
            record:{[weak self] in self?.togglePaulaCapture()},
            export:{[weak self] in self?.exportPaulaCapture()},
            discard:{[weak self] in self?.discardPaulaCapture()},
            exportVoices:{[weak self] in self?.exportPaulaVoices()},
            applyOutput:{[weak self] in self?.applyPaulaOutput()},
            refreshOutputs:{[weak self] in self?.refreshPaulaOutputs()}))
        studioPanel=p;syncStudioCapture();refreshAudioMenu();refreshPaulaOutputs()
        studioModel.status=paused ? "Paused — resume to measure" : "Monitoring original guest PCM"
        p.center();p.makeKeyAndOrderFront(nil)
    }
    private func applyPaulaEQ(){
        guard ready,paused,!busy,!closing,!studioExportInFlight,studioModel.eq.valid,
              studioCapture.state != .recording else{studioModel.status="Pause the game before applying EQ.";return}
        if raw4Active{worker.sync{lotus_preview_audio_raw4_stop()};raw4Active=false;raw4Levels=nil}
        let q=studioModel.eq
        audio?.shutdown();audio=nil
        do{
            audio=try HostPCMOutput(muted:configuration.muted,ntsc:activeVideo == .ntsc,
                                    eqGains:[q.bass,q.middle,q.treble],outputID:selectedPaulaOutput,bufferProfile:bufferProfileForSession)
            audio?.setVolume(configuration.volume,muted:configuration.muted)
            audio?.suspend();audioError=nil;studioModel.status="Digital HD applied. Return to the game to listen."
        }catch{fallbackToOriginal("EQ output unavailable: "+String(describing:error))}
        refreshAudioMenu()
    }
    private func refreshPaulaOutputs(){
        studioModel.outputDevices=PaulaAudioRoutes.outputs()
        if let id=selectedPaulaOutput,!studioModel.outputDevices.contains(where:{$0.id==id}){
            studioModel.status="Selected output is no longer available."
        }
        studioModel.route=audio?.routeReading()
        studioModel.bufferReading=audio?.bufferReading()
        studioModel.guestClock=guestClock.reading
    }
    private func applyPaulaOutput(){
        guard ready,paused,!busy,!closing,!studioExportInFlight,studioCapture.state != .recording else{
            studioModel.status="Pause the game and stop capture before selecting output.";return
        }
        let desired:UInt32?=studioModel.selectedOutput==0 ? nil:studioModel.selectedOutput
        let requestedBuffer=studioModel.bufferProfile
        if let id=desired,PaulaAudioRoutes.device(id)==nil{
            studioModel.status="Output unavailable. Refresh the device list.";return
        }
        // Keep the profile and actual applied EQ, not the unapplied UI draft.
        let spatial=raw4Active,gains=audio?.appliedEQ
        audio?.shutdown();audio=nil
        do{
            audio=try HostPCMOutput(muted:configuration.muted,ntsc:activeVideo == .ntsc,
                spatial:spatial,eqGains:gains,outputID:desired,bufferProfile:requestedBuffer.rawValue)
            audio?.setVolume(configuration.volume,muted:configuration.muted)
            audio?.suspend()
            selectedPaulaOutput=desired;selectedBufferProfile=requestedBuffer;audioError=nil
            studioModel.status="Output and buffer applied for this session."
        }catch{fallbackToOriginal("Output selection failed: "+String(describing:error))}
        refreshAudioMenu();refreshPaulaOutputs()
    }
    private func syncStudioCapture(){
        if studioOwnsRaw4 && studioCapture.state != .recording {
            worker.sync{lotus_preview_audio_raw4_stop()}
            studioOwnsRaw4=false
        }
        studioModel.frames=studioCapture.frames
        studioModel.recording=studioCapture.state == .recording
        studioModel.canExport=studioCapture.state == .complete && !studioExportInFlight
        studioModel.canExportVoices=studioModel.canExport && studioCapture.includesRaw4
    }
    private func togglePaulaCapture(){
        guard ready,!closing,!studioExportInFlight else{return}
        if studioCapture.state == .recording {
            studioCapture.stop();studioModel.status="Capture stopped — private PCM ready";syncStudioCapture();return
        }
        guard paused,!busy else{studioModel.status="Pause the game before arming capture.";return}
        guard studioCapture.state == .idle else{studioModel.status="Export or discard the previous capture first.";return}
        let voices=studioModel.captureVoices
        if voices && !raw4Active {
            guard worker.sync(execute:{lotus_preview_audio_raw4_start() != 0}) else{
                studioModel.status="RAW4 monitor unavailable. Original playback is unchanged.";return
            }
            studioOwnsRaw4=true
        }
        do{try studioCapture.start(includeRaw4:voices);studioModel.status="Armed — resume to capture up to 30 seconds."}
        catch{
            studioModel.status="Capture could not start."
            if studioOwnsRaw4{worker.sync{lotus_preview_audio_raw4_stop()};studioOwnsRaw4=false}
        }
        syncStudioCapture()
    }
    private func discardPaulaCapture(){
        guard !studioExportInFlight,studioCapture.state != .recording else{return}
        studioCapture.discard();syncStudioCapture();studioModel.status="Capture discarded."
    }
    private func exportPaulaCapture(){
        guard ready,paused,!busy,!closing,!studioExportInFlight,studioCapture.state == .complete else{
            studioModel.status="Pause the game and complete capture before exporting.";return
        }
        let format=studioModel.masterFormat,enhance=studioModel.enhanceMaster,q=studioModel.eq
        let panel=NSSavePanel();panel.allowedFileTypes=["flac"];panel.nameFieldStringValue="Paula-master.flac"
        panel.message="Choose a new private destination. "+format.rawValue
        guard panel.runModal() == .OK,let url=panel.url,paused,!busy,!closing,
              let pcm=try? studioCapture.completedPCM() else{return}
        studioExportInFlight=true;syncStudioCapture();studioModel.status="Mastering and verifying FLAC…"
        DispatchQueue.global(qos:.utility).async{[weak self] in
            let result=Result{try PaulaMastering.exportStereo(pcm,format:format,enhance:enhance,eq:q,to:url)}
            DispatchQueue.main.async{
                guard let self=self else{return}
                self.studioExportInFlight=false;self.syncStudioCapture()
                switch result {
                case .success(let r):self.studioModel.status="Verified FLAC — \(r.rate) Hz / \(r.bits)-bit / \(r.frames) frames"
                case .failure(let e):self.studioModel.status="Export failed: "+String(describing:e)
                }
            }
        }
    }
    private func exportPaulaVoices(){
        guard ready,paused,!busy,!closing,!studioExportInFlight,
              studioCapture.state == .complete else{studioModel.status="Pause and complete RAW4 capture first.";return}
        let panel=NSOpenPanel();panel.canChooseDirectories=true;panel.canChooseFiles=false
        panel.allowsMultipleSelection=false;panel.message="Choose a private parent folder for four mono FLAC stems."
        guard panel.runModal() == .OK,let parent=panel.url,paused,!busy,!closing,
              let raw=try? studioCapture.completedRaw4() else{return}
        let folder=parent.appendingPathComponent("Paula-stems-"+UUID().uuidString,isDirectory:true)
        studioExportInFlight=true;syncStudioCapture();studioModel.status="Verifying four discrete chip voices…"
        DispatchQueue.global(qos:.utility).async{[weak self] in
            let result=Result{try PaulaMastering.exportRaw4(raw,to:folder)}
            DispatchQueue.main.async{
                guard let self=self else{return}
                self.studioExportInFlight=false;self.syncStudioCapture()
                switch result{
                case .success:self.studioModel.status="Four verified mono stems: "+folder.lastPathComponent
                case .failure(let e):self.studioModel.status="Stem export failed: "+String(describing:e)
                }
            }
        }
    }
    #endif
    @objc private func openUserManual(){
        guard !closing,window != nil else{return}
        if let viewer=manualViewer{viewer.showReader();return}
        guard window.attachedSheet==nil,configurationPanel==nil,quickOverlay==nil,mappingPanel==nil else{return}
        do{
            let catalogue=try LotusManualCatalogue.load()
            if ready && !paused{togglePause()}
            let viewer=LotusManualWindow(catalogue:catalogue,defaults:defaults){[weak self] in
                guard let self=self else{return}
                self.manualViewer=nil;self.game?.pressed.removeAll();self.resetControllerRuntime();self.studioReturnGate.begin()
                if !self.closing{self.window?.makeKeyAndOrderFront(nil);self.window?.makeFirstResponder(self.game)}
            }
            manualViewer=viewer;viewer.showReader()
        }catch{backupNotice("Manual unavailable",error.localizedDescription)}
    }
    private var backupActionsAllowed:Bool {
        ready && !closing && !smoke && !audioSmoke && !gameOnly && manualViewer==nil && quickOverlay==nil && configurationPanel==nil && mappingPanel==nil && window.attachedSheet==nil
    }
    private func backupNotice(_ title:String,_ message:String){
        let a=NSAlert();a.messageText=title;a.informativeText=message;a.addButton(withTitle:"OK");a.beginSheetModal(for:window)
    }
    private func settingsArchive()throws->Data {
        try LotusSettingsBackup.capture(configuration:configuration,controllers:controllerProfiles,defaults:defaults).archive(build:PreviewBuild.version)
    }
    @discardableResult private func writeSettingsBackup(onlyIfChanged:Bool=false)throws->URL? {
        let data=try settingsArchive(),folder=LotusSettingsBackup.folder
        let digest=try BackupEngine.inspect(data,game:LotusSettingsBackup.gameID).sha256
        if onlyIfChanged,BackupEngine.latestDigest(folder:folder,game:LotusSettingsBackup.gameID)==digest{return nil}
        return try BackupEngine.save(data,game:LotusSettingsBackup.gameID,folder:folder)
    }
    @objc private func createSettingsBackup(){
        guard backupActionsAllowed else{return}
        if !paused{togglePause()}
        do{let u=try writeSettingsBackup();backupNotice("Settings backup created",u?.lastPathComponent ?? "Settings unchanged.")}
        catch{backupNotice("Backup failed",error.localizedDescription)}
    }
    @objc private func showBackupFolder(){
        guard backupActionsAllowed else{return}
        if !paused{togglePause()}
        do{try FileManager.default.createDirectory(at:LotusSettingsBackup.folder,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700]);NSWorkspace.shared.open(LotusSettingsBackup.folder)}
        catch{backupNotice("Backup folder unavailable",error.localizedDescription)}
    }
    @objc private func restoreSettingsBackup(){
        guard backupActionsAllowed else{return}
        if !paused{togglePause()}
        let panel=NSOpenPanel();panel.canChooseDirectories=false;panel.allowsMultipleSelection=false
        panel.title="Restore Settings Backup";panel.message="Choose a private .lotusbackup file. Race progress is not included."
        panel.beginSheetModal(for:window){[weak self] result in
            guard let self=self,result == .OK,let url=panel.url,!self.closing else{return}
            do{
                let data=try BackupEngine.read(url),incoming=try LotusSettingsBackup.load(data)
                let confirm=NSAlert();confirm.messageText="Restore saved settings?"
                confirm.informativeText="A verified backup of your current settings is created first. Display, audio and controller settings are restored. Version 2 also restores the visual library and interface language; version 1 preserves them. CPU and video timing changes apply on the next launch. The race stays paused."
                confirm.addButton(withTitle:"Restore");confirm.addButton(withTitle:"Cancel")
                confirm.beginSheetModal(for:self.window){[weak self] response in
                    guard let self=self,response == .alertFirstButtonReturn,!self.closing else{return}
                    do{
                        _=try self.writeSettingsBackup()
                        try incoming.restore(to:self.defaults)
                        self.refreshSettingsCommand()
                        self.stickSession.clear();self.smartRouting.set(nil);self.controllerProfiles=incoming.controllers;self.resetControllerRuntime();self.studioReturnGate.begin()
                        let changed=LotusLaunchChoice(incoming.configuration).needsPrompt(from:LotusLaunchChoice(self.configuration),active:self.activeChoice)
                        self.applyConfiguration(incoming.configuration,persist:false)
                        if !changed {self.backupNotice("Settings restored","Previous settings saved in Backup Folder. Press Esc to resume or restart to apply CPU/timing changes.")}
                    }catch{self.backupNotice("Restore failed",error.localizedDescription)}
                }
            }catch{self.backupNotice("Backup rejected",error.localizedDescription)}
        }
    }
    func applicationWillTerminate(_ notification:Notification){
        guard ready,!smoke,!audioSmoke else{return}
        do{_ = try writeSettingsBackup(onlyIfChanged:true)}
        catch{fputs("Automatic settings backup failed: \(error.localizedDescription)\n",stderr)}
    }
    @objc private func showAbout(){
        let credits=NSAttributedString(string:"Ultimate Lotus 2 for Mac\nAmigaRecompKit • ARM64 / Metal / Paula\nActive engine: "+activeEngine.title+"\n\nRetrobyte / Ultimate MiSTer\nIndependent research port. Private local builds may include user-supplied game data. Source distribution includes none.\nMusashi compatibility remains available.\n\nSource: github.com/RetroShopPT/Lotus2Recomp",attributes:[.font:NSFont.monospacedSystemFont(ofSize:11,weight:.regular)])
        NSApp.orderFrontStandardAboutPanel(options:[.applicationName:"Ultimate Lotus 2 for Mac",.applicationVersion:PreviewBuild.version,.version:"Research preview",.credits:credits])
    }
    #if LOTUS_SPARKLE
    private func refreshSparkleMenu(){
        autoUpdateMenu?.state=sparkle.automatic ? .on:.off
        downloadsMenu?.state=sparkle.downloads ? .on:.off
        betaMenu?.isHidden = !sparkle.active
        betaMenu?.state = sparkle.betaEnabled ? .on : .off
    }
    @objc private func toggleUpdateDownloads(){sparkle.toggleDownloads();refreshSparkleMenu()}
    @objc private func chooseUpdatesFolder(){
        guard PreviewBuild.updatesAllowed, !sparkle.checkingFolder else { return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.message = "Select the locally synchronized Lotus updates folder containing appcast.xml and its packages."
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        let connected = sparkle.active
        let previousTitle = updateMenu?.title
        if !connected { updateMenu?.title = "Checking Updates Folder…" }
        sparkle.chooseFolder(folder) { [weak self] issue in
            guard let self = self else { return }
            if let issue = issue {
                if !connected { self.updateMenu?.title = previousTitle ?? "Choose Updates Folder…" }
                let alert = NSAlert()
                alert.messageText = "Updates folder not changed"
                alert.informativeText = issue.rawValue
                alert.runModal()
            } else if connected {
                let alert = NSAlert()
                alert.messageText = "Updates folder saved"
                alert.informativeText = "The new folder will be used next time you open Lotus. Current downloads can finish."
                alert.runModal()
            } else {
                self.updateMenu?.title = "Check for Updates…"
                self.downloadsMenu?.isHidden = false
                self.refreshSparkleMenu()
                self.sparkle.check()
            }
        }
    }

    @objc private func toggleBetaUpdates(){sparkle.toggleBeta();refreshSparkleMenu()}
    #endif
    @objc private func toggleUpdateChecks(){
        guard PreviewBuild.updatesAllowed else{return}
        #if LOTUS_SPARKLE
        if sparkle.active{sparkle.toggleAutomatic();refreshSparkleMenu();return}
        #endif
        let enabled = !autoUpdateEnabled
        defaults.set(enabled,forKey:"CheckSourceUpdates");autoUpdateMenu?.state=enabled ? .on:.off
        if enabled{checkUpdates(manual:false)}
    }
    @objc private func checkForUpdates(){
        guard !gameOnly,PreviewBuild.updatesAllowed else{return}
        #if LOTUS_SPARKLE
        if sparkle.active{sparkle.check();return}
        chooseUpdatesFolder()
        return
        #else
        checkUpdates(manual:true)
        #endif
    }
    private func checkUpdates(manual:Bool){
        guard !updateInFlight,PreviewBuild.updatesAllowed else{return}
        updateInFlight=true;updateMenu?.title="Checking for Updates…"
        AmigaUpdateCheck.fetch(from:updateURL){[weak self] feed in
            DispatchQueue.main.async{
                guard let self=self,!self.closing else{return}
                self.updateInFlight=false;self.updateMenu?.title="Check for Updates…"
                if feed != nil{self.defaults.set(Date().timeIntervalSince1970,forKey:"LastSourceUpdateCheck")}
                let current=AmigaUpdateVersion(String(PreviewBuild.version.split(separator:" ").first ?? "0.0"))
                let available=feed.flatMap{AmigaUpdateVersion($0.version)}
                let newer=available.map{v in current.map{$0<v} ?? false} ?? false
                if newer,let f=feed{self.updateMenu?.title="Update Available — "+f.version}
                guard manual,let w=self.window else{return}
                let alert=NSAlert()
                alert.messageText=feed==nil ? "Unable to check for updates":newer ? "Source version "+(feed?.version ?? "")+" is available":"You're up to date"
                alert.informativeText=feed==nil ? "The version feed could not be verified. No changes were made.":newer ? (feed?.notes ?? "")+"\n\nOpen the GitHub project for release notes. The private game build is installed separately.":"The published source version matches or precedes this build. No binary is downloaded or installed automatically."
                alert.addButton(withTitle:"OK")
                if newer{alert.addButton(withTitle:"Open GitHub")}
                alert.beginSheetModal(for:w){response in if response == .alertSecondButtonReturn{NSWorkspace.shared.open(self.sourceURL)}}
            }
        }
    }
    private func applyConfiguration(_ value:AmigaGameConfiguration,persist:Bool=true){
        let previous=LotusLaunchChoice(configuration)
        var value=value;value.normalize();configuration=value
        let target=LotusLaunchChoice(value)
        if ready && target.needsPrompt(from:previous,active:activeChoice){
            DispatchQueue.main.async{[weak self] in
                guard let self=self,LotusLaunchChoice(self.configuration)==target else{return}
                self.offerRestart()
            }
        }
        if persist && !smoke && !audioSmoke {value.save(defaults)}
        presenter.mode=CRTMode(rawValue:value.displayMode) ?? .arcade
        presenter.intensity=Float(value.intensity);presenter.aspect43=value.aspect43
        presenter.shadowMask=value.selectedMask
        presenter.shadowStrength=Float(value.shadowStrength)
        presenter.shadowPitch=value.shadowPitch
        presenter.shadowCompensation=value.shadowCompensation
        presenter.displayOptions=value.displayOptions
        presenter.softPicture=value.softEnabled
        presenter.enhancedMotion=activeVideo == .enhanced || (value.promotionEnabled && activeVideo == .pal)
        presenter.smoothMotion=value.motionEnabled(for:activeVideo)
        presenter.motionInterval=activeVideo.interval
        // Presentation timing is independent of CPU/audio time. Normal
        // gameplay draws on the display clock, not the emulation worker.
        motionRendering=(!smoke && !audioSmoke)||displaySmoke
        updatePresentationRate()
        fpsLabel?.isHidden = !value.fpsVisible;fpsMenu?.state=value.fpsVisible ? .on:.off
        fpsMeter.reset();neoMeter.reset();neoRasterSample=nil
        game.enableSetNeedsDisplay = !motionRendering
        game.isPaused = !motionRendering || paused
        pictureLabel?.stringValue=presenter.mode.name+(value.selectedMask == .original ? "":" / "+value.selectedMask.name)
        reconcileControllerBackend(force:true)
        swapPorts=value.swapPorts;fireUsage=UInt32(value.fireButton)
        audio?.setVolume(value.volume,muted:value.muted || audioSmoke)
        game.draw()
    }
    private func updatePresentationRate(){
        let requested=configuration.preferredFPS(screenMaximum:window.screen?.maximumFramesPerSecond ?? NSScreen.main?.maximumFramesPerSecond ?? 60,activeVideo:activeVideo)
        d10Governor.configure(enabled:d10Requested,requestedFPS:requested,nominalFields:1/activeVideo.interval)
        applyD10Presentation()
    }
    private func applyD10Presentation(){
        presenter.d10Tier=d10Governor.enabled ? d10Governor.tier:nil
        game.preferredFramesPerSecond=d10Governor.effectiveFPS
        presenter.presentationFPS=game.preferredFramesPerSecond
    }
    private func observeD10(){
        // Accelerated tests are not wall-clock guest cadence.
        guard d10Governor.enabled,!smoke,!paused else{return}
        if d10Governor.observe(time:ProcessInfo.processInfo.systemUptime,fields:status.frame){
            applyD10Presentation()
            print("D10_TIER \(d10Governor.summary)")
            fflush(stdout)
        }
    }
    private var d10Summary:String{
        let draw=d10Governor.summary+" | draw p90 "+d10DrawTiming.summary
        let host=" | worker p90 "+d10WorkerTiming.summary+" | handoff p90 "+d10HandoffTiming.summary
        return draw+host+" | acquire p90 "+drawableTiming.summary+" | encode+submit p90 "+encodeTiming.summary
    }
    @objc private func toggleFPSCounter(){
        guard quickOverlay==nil else{return}
        var value=configuration;value.showFPS = !value.fpsVisible
        applyConfiguration(value)
    }
    private func updateFPS(){
        guard configuration.fpsVisible,!paused else{return}
        if let rates=fpsMeter.sample(now:ProcessInfo.processInfo.systemUptime,draws:draws,fields:status.frame){
            fpsSamples+=1;recentFPS.append(rates);if recentFPS.count>5{recentFPS.removeFirst()}
            let stamp=ProcessInfo.processInfo.systemUptime
            let details=neoMeter.sample(now:stamp,counters:presenter.neoCounters)
            let old=neoRasterSample;neoRasterSample=(stamp,status.changed_rasters)
            let rasterRate=old.map{stamp>$0.time && status.changed_rasters >= $0.count ? Double(status.changed_rasters-$0.count)/(stamp-$0.time):0} ?? 0
            if let d=details {
                fpsLabel.stringValue=String(format:"  Render %.1f | %@ %.1f | Δ Raster %.1f | Interp %.1f | Repeat %.1f  ",rates.0,activeVideo.shortName,rates.1,rasterRate,d.interpolated,d.repeated)
            }else{fpsLabel.stringValue=String(format:"  Render %.1f FPS  |  %@ %.1f Hz  ",rates.0,activeVideo.shortName,rates.1)}
            if configuration.displayOptions.telemetry {fpsLabel.stringValue += " | " + presenter.displayCounters.summary + " | " + presenter.pacingSummary}
            if ProcessInfo.processInfo.arguments.contains("--fps-trace") {
                let c=presenter.neoCounters
                print("NEO_FPS time=\(stamp) field=\(status.frame) raster=\(status.changed_rasters) cycles=\(status.cycles) rendered=\(c.rendered) interpolated=\(c.interpolated) repeated=\(c.repeated) target=\(game.preferredFramesPerSecond)")
            }
        }
    }
    private func interfaceDashboardSnapshot()->[String:[InterfaceReading]] {
        // Capture existing host-side data before togglePause clears the rate meter.
        // No additional guest calls, device feature reports or polling are introduced.
        let now=ProcessInfo.processInfo.systemUptime
        let sample = !paused && configuration.fpsVisible ? recentFPS.last : nil
        let stamp = sample != nil ? neoRasterSample?.time : nil
        let hostAudio = audio.map { paused ? "Paused" : ($0.running ? "Available" : "Stopped") }
        let nativeShare=dashboardNativeCounts.map{String(format:"%.1f%%",Double($0.native)*100/Double($0.fetched))}
        return [
            "cpu":[.init("Guest cycle count",String(status.cycles),.snapshot),
                   .init("Native dispatch share (not speedup)",nativeShare,.snapshot)],
            "display":[.rate("Render draws/s",sample?.0,unit:"FPS",sampledAt:stamp,now:now),
                       .rate("Guest fields/s",sample?.1,unit:"Hz",sampledAt:stamp,now:now),
                       .init("Host render request",game.map { String($0.preferredFramesPerSecond)+" FPS" },.snapshot),
                       .init("Render errors",String(renderErrors),.snapshot),
                       .init("Drawable pacing (recent window)",presenter.d7Settings.pacing ? presenter.d7PacingSummary:nil,.snapshot),
                       .init("Adaptive bloom",presenter.d7Settings.adaptiveBloom ? presenter.d9BloomSummary:nil,.snapshot),
                       .init("Realtime protection",d10Requested ? d10Summary:nil,.snapshot),
                       .init("Display output",presenter.d12OutputSummary,.snapshot)],
            "controller":[.init("Active host backend",classicMode ? (hidAvailable ? "Classic USB HID":"Classic USB HID unavailable") : "GameController",.snapshot)],
            "audio":[.init("Host audio output",hostAudio,.snapshot),
                     .init("Original PCM backend",ready ? audioBackend:nil,.snapshot),
                     .init("Host renderer",audio.map{$0.rendererName},.snapshot),
                     .init("RAW4 channel peaks",raw4Levels,.snapshot),
                     .init("Audio fallback",audioError,.snapshot),
                     .init("Queued PCM frames",audio.map{String($0.budget.pending)},.snapshot)],
            "chipset":[.init("Guest fields",String(status.frame),.snapshot),.init("Blitter operations",String(status.blits),.snapshot)]
        ]
    }
    private func synchronizeInterfaceSupport()->Bool {
        interfaceHost.synchronize(configuration:configuration,video:activeVideo,pictureNames:CRTMode.allCases.map{$0.name},
            manualAvailable:(try? LotusManualCatalogue.load()) != nil,backupAvailable:!smoke && !audioSmoke)
    }
    private func studioFeatureTicket(_ action:LotusStudioAction)->InterfaceActionTicket? {
        guard ready,!closing,synchronizeInterfaceSupport() else{return nil}
        return interfaceHost.actionTicket(for:action)
    }
    private func openStudioFeature(_ action:LotusStudioAction,ticket:InterfaceActionTicket){
        guard ready,!closing,paused,let panel=configurationPanel,panel.window?.attachedSheet==nil,mappingPanel==nil,
              quickOverlay==nil,manualViewer==nil,window.attachedSheet==nil,
              synchronizeInterfaceSupport(),interfaceHost.canOpen(action,ticket:ticket) else{return}
        // A page route stays within Studio: no pause ownership transfer or modal tool.
        if let pageID=action.pageID{panel.openHostPage(pageID);return}
        if action == .setupWizard {panel.openSetupWizard();return}
        if action == .maxPerformance {panel.openMaxPerformance();return}
        guard !gameOnly else{return}
        // Closing Studio must not resume gameplay while transitioning to another modal tool.
        resumeAfterConfiguration=false
        configurationPanel?.close()
        guard configurationPanel==nil,!closing else{return}
        switch action {
        case .createBackup:createSettingsBackup()
        case .restoreBackup:restoreSettingsBackup()
        case .backupFolder:showBackupFolder()
        case .userManual:openUserManual()
        case .displaySettings,.audioSettings,.controllerSettings,.cpuSettings,.setupWizard,.maxPerformance:break // handled above
        }
    }
    @MainActor private func makePaulaEditor(scope:UUID)->NSView? {
        #if PAULA_HD_RC2
        guard studioVisualScope==scope,!smoke,!audioSmoke else{return nil}
        refreshAudioMenu();refreshPaulaOutputs();syncStudioCapture()
        let editor=UUID()
        studioAudioEditor=editor
        let supported=Set(InterfacePaulaAction.allCases)
        return InterfacePaulaControls.host(model:studioModel,supported:supported,
            language:LotusInterfacePreferences.language(defaults)){[weak self] action in
            guard let self=self,self.studioVisualScope==scope,self.studioAudioEditor==editor,self.ready,self.paused,!self.closing,
                  let panel=self.configurationPanel,panel.audioPageActive,panel.window?.attachedSheet==nil,
                  self.window.attachedSheet==nil,self.mappingPanel==nil,self.manualViewer==nil,self.quickOverlay==nil else{return}
            guard !self.busy else{self.studioModel.status="Finishing the current frame. Try again when paused.";return}
            guard !self.studioExportInFlight else{self.studioModel.status="Finishing export…";return}
            let state=InterfacePaulaControls.state(model:self.studioModel,supported:supported,
                paused:self.paused,exporting:self.studioExportInFlight)
            guard action.allowed(in:state) else{return}
            switch action {
            case .original,.spatial:
                self.changePaulaProfile(spatial:action == .spatial,fromAudioPage:true)
                self.studioModel.status=self.statusLabel.stringValue
            case .eq: self.applyPaulaEQ()
            case .output: self.applyPaulaOutput()
            case .refresh: self.refreshPaulaOutputs()
            case .capture: self.togglePaulaCapture()
            case .master: self.exportPaulaCapture()
            case .voices: self.exportPaulaVoices()
            case .discard: self.discardPaulaCapture()
            case .monitor:
                // The live meter needs a running game. Preserve a manual pause.
                panel.close()
                if self.configurationPanel == nil { self.openPaulaStudio() }
            }
        }
        #else
        return nil
        #endif
    }
    static func monicaMenuItem(target:AnyObject?) -> NSMenuItem {
        let item=NSMenuItem(title:MonicaHD.name+"…",action:#selector(showMonicaHD),keyEquivalent:"d")
        item.target=target
        item.keyEquivalentModifierMask=[.command,.shift]
        item.toolTip="Pause and compare CRT profiles in Display Studio"
        return item
    }
    @objc private func showMonicaHD(){
        guard ready,!closing,manualViewer==nil,quickOverlay==nil,mappingPanel==nil,
              window.attachedSheet==nil,configurationPanel?.window?.attachedSheet==nil else{return}
        // Share the settings controller's pause, validation and resume path.
        showConfiguration()
        configurationPanel?.openMonicaHDFromMenu()
    }
    @objc private func showConfiguration(){
        guard ready,!closing,manualViewer==nil,quickOverlay==nil,window.attachedSheet==nil else{return}
        if let panel=configurationPanel {panel.window?.makeKeyAndOrderFront(nil);return}
        #if PAULA_HD_RC2
        // Keep only one editor on screen, without destroying its session state.
        studioPanel?.orderOut(nil)
        #endif
        let dashboardSnapshot=interfaceDashboardSnapshot()
        // Existing counters only; keep the old detailed entry snapshot and add scoped capability rows.
        var metrics:[InterfaceMetric]=[.init(.performance,"Render errors",Double(renderErrors),unit:"count"),
                                      .init(.performance,"Guest fields",Double(status.frame),unit:"count")]
        if let audio=audio { metrics.append(.init(.audio,"Queued PCM frames",Double(audio.budget.pending),unit:"frames")) }
        _=synchronizeInterfaceSupport()
        let featureSnapshot=interfaceHost.dashboard(configuration:configuration,video:activeVideo,
            pictureNames:CRTMode.allCases.map{$0.name},metrics:metrics,now:ProcessInfo.processInfo.systemUptime)

        attractCapture.stop()
        resumeAfterConfiguration = !paused
        if resumeAfterConfiguration {togglePause()}
        let scope=UUID();studioVisualScope=scope
        let panel=AmigaConfigurationWindow(title:"Ultimate Lotus 2",configuration:configuration,activeEngine:activeEngine,
            hybridAvailable:PreviewBuild.hybridAvailable,displayNames:CRTMode.allCases.map{$0.name},activeVideo:activeVideo,
            changed:{[weak self] value in self?.applyConfiguration(value)},
            fullscreen:{[weak self] in self?.toggleFullScreen()},
            configureControllers:{[weak self] in self?.showControllerMapping()},
            buildVersion:PreviewBuild.version,
            checkUpdates:PreviewBuild.updatesAllowed ? {[weak self] in self?.checkForUpdates()} : nil,
            showAbout:{[weak self] in self?.showAbout()},themeDefaults:defaults,
            dashboardSnapshot:dashboardSnapshot,featureSnapshot:featureSnapshot,
            featureTicket:{[weak self] action in self?.studioFeatureTicket(action)},
            featureAction:{[weak self] action,ticket in self?.openStudioFeature(action,ticket:ticket)},
            readVisual:{[weak self] in
                guard let self=self,self.studioVisualScope==scope,self.ready,self.paused,!self.closing,
                      self.configurationPanel != nil,self.manualViewer==nil,self.quickOverlay==nil,self.mappingPanel==nil else{return nil}
                return self.configuration
            },
            applyVisual:{[weak self] expected,proposed in
                guard let self=self,self.studioVisualScope==scope,self.ready,self.paused,!self.closing,
                      self.configurationPanel?.window?.attachedSheet != nil,self.manualViewer==nil,
                      self.quickOverlay==nil,self.mappingPanel==nil,self.configuration==expected else{return nil}
                self.applyConfiguration(proposed)
                return self.configuration
            },
            studioSampler:{[weak self] in self?.controllerSamples() ?? []},
            assignmentHost:{[weak self] in self?.smartAssignHost(scope:scope)},
            monitorHost:{[weak self] in self?.makeMonitorHost(scope:scope)},
            stickHost:{[weak self] in self?.makeStickHost(scope:scope)},
            captureFrames:attractCapture.frames,recordCapture:{[weak self] in
                guard let self=self,self.ready,self.paused,!self.closing,!self.smoke,!self.audioSmoke else{return false}
                guard self.attractCapture.start(now:ProcessInfo.processInfo.systemUptime) else{return false}
                self.resumeAfterConfiguration=true;return true
            },eraseCapture:{[weak self] in self?.attractCapture.clear()},
            makeAudioControls:{[weak self] in self?.makePaulaEditor(scope:scope)},
            setupHost:{[weak self] in
                guard let self=self else{return .fallback}
                return InterfaceSetupHost(metalDevice:self.presenter.device.name,
                    maximumFPS:self.window.screen?.maximumFramesPerSecond ?? NSScreen.main?.maximumFramesPerSecond ?? 60,
                    neon:DisplayTextureHistory.neonAvailable)
            },
            closed:{[weak self] in
                guard let self=self else{return}
                self.studioVisualScope=nil;self.studioAudioEditor=nil;self.mappingPanel?.close();self.configurationPanel=nil;self.studioReturnGate.begin()
                if !self.closing && self.resumeAfterConfiguration && self.paused {self.togglePause()}
                if !self.closing {self.window.makeKeyAndOrderFront(nil);self.window.makeFirstResponder(self.game)}
            })
        panel.requestRestart={[weak self] in self?.offerRestart()}
        panel.onLanguageChange = { [weak self] in self?.refreshSettingsCommand() }
        configurationPanel=panel;panel.window?.center();panel.showWindow(nil);panel.window?.makeKeyAndOrderFront(nil)
    }
    @objc private func toggleQuickSettings(){
        if quickOverlay != nil{closeQuickSettings();return}
        guard ready,!closing,manualViewer==nil,configurationPanel==nil,mappingPanel==nil,status.fault==0,
              !smoke,!audioSmoke,window.isKeyWindow,window.attachedSheet==nil,let root=window.contentView else{return}
        guard let ticket=interfaceHost.begin(configuration:configuration,video:activeVideo,
            pictureNames:CRTMode.allCases.map{$0.name}) else{return}
        quickHostOverlay=ticket
        let settings=ticket.settings
        let theme=InterfaceTheme.load(defaults,fallback:LotusInterfaceProfile.make(hybridAvailable:PreviewBuild.hybridAvailable).initialTheme)
        // Controller polling is opt-in, shared with the existing Studio preference.
        let sample:(()->(id:String,mask:UInt8)?)? = defaults.bool(forKey:"InterfaceEngine.ControllerNavigation.v1") ? {[weak self] in
            guard let s=self?.controllerSamples().first else{return nil}
            return (s.connection,InterfaceCommand.normalizedMask(directions:s.directions,buttons:s.buttons))
        }:nil
        let overlay=InterfaceQuickOverlay(menu:settings.menu,theme:theme,sampler:sample){[weak self] draft in
            guard let self=self,self.quickHostOverlay?.draftID==ticket.draftID else{return}
            if let draft=draft,let submission=self.interfaceHost.prepare(ticket,edited:draft,current:self.configuration),
               self.interfaceHost.isCurrent(submission){
                self.applyConfiguration(submission.configuration)
                // Configuration is normalized by applyConfiguration. Read it back after actual host application.
                _=self.interfaceHost.acknowledge(submission,actual:self.configuration,video:self.activeVideo,
                    pictureNames:CRTMode.allCases.map{$0.name})
            }
            self.closeQuickSettings()
        }
        quickSession=InterfaceOverlaySession(alreadyPaused:paused)
        if quickSession?.shouldPause==true{togglePause()}
        game.pressed.removeAll();resetControllerRuntime()
        quickOverlay=overlay;overlay.translatesAutoresizingMaskIntoConstraints=false
        root.addSubview(overlay,positioned:.above,relativeTo:nil)
        NSLayoutConstraint.activate([overlay.leadingAnchor.constraint(equalTo:root.leadingAnchor),overlay.trailingAnchor.constraint(equalTo:root.trailingAnchor),overlay.topAnchor.constraint(equalTo:root.topAnchor),overlay.bottomAnchor.constraint(equalTo:root.bottomAnchor)])
        root.layoutSubtreeIfNeeded()
        guard window.makeFirstResponder(overlay) else{closeQuickSettings();return}
        overlay.startInput()
    }
    private func closeQuickSettings(allowResume:Bool=true){
        guard let overlay=quickOverlay else{return}
        overlay.stopInput();overlay.removeFromSuperview();quickOverlay=nil
        if let ticket=quickHostOverlay {interfaceHost.cancel(ticket)}
        quickHostOverlay=nil
        game.pressed.removeAll();resetControllerRuntime();studioReturnGate.begin()
        let resume=quickSession?.finish(allowResume:allowResume && !closing && status.fault==0) ?? false
        quickSession=nil
        if resume && paused{togglePause()}
        if !closing{window.makeFirstResponder(game)}
    }
    private func refreshPauseOverlay(){
        pauseOverlay.update(pauseState,language:LotusInterfacePreferences.language(defaults),gameTitle:"Ultimate Lotus 2")
    }
    @objc private func pauseButton(){
        guard ready,!closing,status.fault==0,manualViewer==nil,configurationPanel==nil,
              quickOverlay==nil,mappingPanel==nil,window.attachedSheet==nil else{return}
        if paused && !pauseState.mayResume(generation:pauseGeneration,inFlight:busy){return}
        togglePause()
        window.makeFirstResponder(game)
    }
    @objc private func toggleFullScreen(){
        guard manualViewer==nil else{return}
        closeQuickSettings();configurationPanel?.close()
        window.toggleFullScreen(nil)
    }
    private func setGameOnly(_ enabled:Bool){
        guard enabled != gameOnly else{return}
        gameOnly=enabled
        #if LOTUS_SPARKLE
        if PreviewBuild.updatesAllowed{
            sparkle.deferred=enabled
            if !enabled{sparkle.resumeChecks()}
        }
        #endif
        NSLayoutConstraint.deactivate(enabled ? windowedConstraints:fullscreenConstraints)
        for view in chromeViews {view.isHidden=enabled}
        NSLayoutConstraint.activate(enabled ? fullscreenConstraints:windowedConstraints)
        window.contentView?.layoutSubtreeIfNeeded()
        window.makeFirstResponder(game)
        game.draw()
    }
    func windowWillEnterFullScreen(_ notification:Notification){
        closeQuickSettings();configurationPanel?.close()
        setGameOnly(true)
    }
    func windowDidEnterFullScreen(_ notification:Notification){
        window.makeFirstResponder(game)
        if fullscreenSmoke {
            window.contentView?.layoutSubtreeIfNeeded()
            precondition(gameOnly && chromeViews.allSatisfy{$0.isHidden} && configurationPanel==nil && mappingPanel==nil)
            precondition(game.frame.equalTo(window.contentView!.bounds))
            precondition(window.firstResponder === game)
            print("PASS: native fullscreen contains only the Metal game surface")
            fflush(stdout)
        }
    }
    func windowWillExitFullScreen(_ notification:Notification){closeQuickSettings()}
    func windowDidExitFullScreen(_ notification:Notification){
        setGameOnly(false)
        if fullscreenTestFinishing {
            precondition(!gameOnly && chromeViews.allSatisfy{!$0.isHidden})
            precondition(windowedConstraints.allSatisfy{$0.isActive} && fullscreenConstraints.allSatisfy{!$0.isActive})
            print("PASS: windowed configuration controls restored")
            fflush(stdout)
            exit(0)
        }
    }
    func windowDidFailToEnterFullScreen(_ window:NSWindow){
        closeQuickSettings();setGameOnly(false)
        if fullscreenSmoke {exit(8)}
    }
    func window(_ window:NSWindow,willUseFullScreenPresentationOptions proposedOptions:NSApplication.PresentationOptions)->NSApplication.PresentationOptions{
        var options=proposedOptions
        options.remove([.hideDock,.hideMenuBar])
        options.insert([.autoHideDock,.autoHideMenuBar])
        return options
    }
    private func open(_ path:String) {
        let recovery=restoreOnOpen
        if recovery != nil {statusLabel.stringValue="Recovering race…"}
        let engine=activeEngine,video=activeVideo,wantsSpatial=spatialSmoke,wantsStudio=studioSmoke
        let requestedBuffer=ProcessInfo.processInfo.arguments.first(where:{$0.hasPrefix("--buffer=")}).map{String($0.dropFirst(9))} ?? "classic"
        let legacyAudio=ProcessInfo.processInfo.environment["LOTUS_LEGACY_PAULA"]=="1"
        worker.async { [weak self] in
            #if LOTUS_HYBRID_PREVIEW
            lotus_native_set_enabled(engine == .hybrid ? 1:0)
            #endif
            precondition(lotus_preview_set_ntsc(video == .ntsc ? 1:0) != 0)
            precondition(Double(lotus_preview_cpu_hz())==video.cpuHz && Double(lotus_preview_frame_cycles())==video.frameCycles)
            if legacyAudio{precondition(lotus_preview_audio_select_legacy() != 0)}
            if engine == .rc1{precondition(lotus_preview_select_rc1() != 0)}
            #if LOTUS_FAITHFUL
            if engine == .faithful{precondition(lotus_preview_select_faithful() != 0)}
            #endif
            if engine == .t3{precondition(lotus_preview_select_t3() != 0)}

            if let model=engine.musashiModel{precondition(lotus_preview_select_musashi_model(model) != 0)}
            let code=path.withCString{lotus_preview_open($0)}
            if code==0,let model=engine.musashiModel{
                precondition(lotus_preview_musashi_model()==model)
                if self?.smoke==true || self?.audioSmoke==true {print("MUSASHI_MODEL \(model)")}
            }
            #if LOTUS_FAITHFUL
            if code == 0 {precondition((lotus_preview_faithful_active() != 0) == (engine == .faithful))}
            #endif
            if code == 0 {precondition((lotus_preview_t3_active() != 0) == (engine == .t3))}
            let pcmEnabled=code==0 ? lotus_preview_audio_enable() != 0:false
            let backend=lotus_preview_audio_backend()==1 ? "ARK Original":"Original"
            var recoveredImage=Data(),recoveredStatus=LotusPreviewStatus()
            if let entry=recovery,code==0,let host=self {
                do {
                    guard entry.engine==engine,entry.video==video,pcmEnabled else{throw LotusCheckpoint.Failure.invalid}
                    recoveredImage=try host.history.replay(entry){percent in
                        DispatchQueue.main.async{[weak host] in host?.statusLabel.stringValue="Recovering race… "+String(percent)+"%"}
                    }
                    lotus_preview_status(&recoveredStatus)
                }catch{
                    DispatchQueue.main.async{[weak host] in
                        guard let host=host,!host.closing else{return}
                        host.statusLabel.stringValue="Recovery stopped. Reopen normally."
                        host.restartError(error,parent:host.window)
                    }
                    return
                }
            }
            let image=recoveredImage,settled=recoveredStatus
            let tapped=(wantsSpatial || wantsStudio) && pcmEnabled && lotus_preview_audio_raw4_start() != 0
            DispatchQueue.main.async {
                guard let self=self,!self.closing else{return}
                if code != 0 {
                    self.statusLabel.stringValue=code==2 ? "ADF não suportado: hash diferente da versão CPY de referência." : "Não foi possível abrir o ADF (erro \(code))."
                    if self.smoke || self.audioSmoke {exit(2)}
                    return
                }
                #if LOTUS_ARK_AUDIO_QUALIFICATION
                guard pcmEnabled else{print("ARK_AUDIO_INIT_FAIL");exit(5)}
                #endif
                self.audioBackend=backend
                self.raw4Active=wantsSpatial && tapped
                self.studioOwnsRaw4=wantsStudio && tapped
                self.refreshAudioMenu()
                if (wantsSpatial || wantsStudio) && !tapped{print("AUDIO_ENHANCED_FAIL RAW4 unavailable");exit(5)}
                if self.smoke || self.audioSmoke{print("AUDIO_BACKEND "+backend);fflush(stdout)}
                if !self.smoke {
                    do {
                        guard pcmEnabled else {throw PCMOutputError.format}
                        self.audio=try HostPCMOutput(muted:self.audioSmoke,ntsc:video == .ntsc,spatial:wantsSpatial,
                            eqGains:wantsStudio ? [0,-6,0]:nil,bufferProfile:requestedBuffer)
                        #if PAULA_HD_RC2
                        self.selectedBufferProfile=PaulaBufferProfile(rawValue:requestedBuffer) ?? .classic
                        self.studioModel.bufferProfile=self.selectedBufferProfile
                        if wantsStudio{
                            guard let id=PaulaAudioRoutes.defaultOutputID() else{throw PaulaRouteError.unavailable}
                            // Same device only. Verify explicit selection in the actual game graph.
                            self.audio?.shutdown()
                            self.audio=try HostPCMOutput(muted:true,ntsc:video == .ntsc,eqGains:[0,-6,0],outputID:id,bufferProfile:requestedBuffer)
                            self.selectedPaulaOutput=id
                            guard self.audio?.routeReading().device?.id==id,PaulaAudioRoutes.defaultOutputID()==id else{throw PaulaRouteError.readback}
                            try self.studioCapture.start(includeRaw4:true);self.syncStudioCapture()
                            print("AUDIO_STUDIO_START "+(self.audio?.rendererName ?? "Unavailable")+" localRouteReadback=1")
                        }
                        #endif
                        if wantsSpatial{print("AUDIO_SPATIAL_START "+(self.audio?.rendererName ?? "Unavailable"));fflush(stdout)}
                        self.audio?.setVolume(self.configuration.volume,muted:self.audioSmoke || self.configuration.muted)
                    } catch {self.audioError=String(describing:error);if self.audioSmoke {print("AUDIO_INIT_FAIL \(error)");exit(5)}}
                }
                self.interfaceHost.start(configuration:self.configuration,video:self.activeVideo,
                    pictureNames:CRTMode.allCases.map{$0.name},manualAvailable:(try? LotusManualCatalogue.load()) != nil,
                    backupAvailable:!self.smoke && !self.audioSmoke)
                self.ready=true
                if recovery != nil {
                    self.status=settled
                    self.togglePause()
                    if !image.isEmpty {_=self.presenter.upload(image,sequence:settled.frame);self.game.draw()}
                    self.restoreOnOpen=nil
                    self.statusLabel.stringValue="Checkpoint verified · Esc to resume"
                }
                if !self.smoke && !self.audioSmoke && ProcessInfo.processInfo.environment["LOTUS_OPEN_STUDIO"] == "1" {
                    self.showConfiguration()
                    self.configurationPanel?.openHostPage(1)
                } else if self.startFullscreen {self.toggleFullScreen()}
                #if LOTUS_NC29
                let strictTicks = ProcessInfo.processInfo.environment["LOTUS_NC29_STRICT_TICKS"] == "1"
                #else
                let strictTicks = false
                #endif
                self.timer = LotusTickSource(enabled: strictTicks, foreground: { [weak self] in
                    guard let self, !self.closing, !self.paused, self.manualViewer == nil,
                          self.quickOverlay == nil else { return false }
                    return self.window.isKeyWindow && !self.window.isMiniaturized
                }) { [weak self] in self?.tick() }
            }
        }
    }
    private func smartIdentity(_ sample: AmigaControllerSample) -> AmigaBlissBoxIdentity? {
        guard paused, !busy, !closing, let index = blissBoxIndex(sample) else { return nil }
        var bytes = [UInt8](repeating: 0, count: 5)
        let ok = bytes.withUnsafeMutableBufferPointer {
            classic_hid_blissbox_status(index, $0.baseAddress, 5)
        }
        guard ok == 1, blissBoxIndex(sample) == index else { return nil }
        return AmigaBlissBoxIdentity.decode(bytes, sample: sample)
    }
    private func hidToken(_ sample: AmigaControllerSample?) -> UInt64 {
        guard let s = sample, !s.gameController else { return 0 }
        return hidDescriptions.first { $0.connection == s.connection }?.id ?? 0
    }

    private func monitorReadings() -> [AmigaInputReading?] {
        let samples = controllerSamples()
        let slots = AmigaInputReading.slots(samples, session: smartRouting.session)
        let pads = retainedPads.compactMap { $0.extendedGamepad }
        return slots.map { slot -> AmigaInputReading? in
            guard let s = slot else { return nil }
            if s.gameController {
                guard let i = samples.firstIndex(where:{ $0.connection == s.connection }), pads.indices.contains(i) else { return nil }
                let stick = pads[i].leftThumbstick
                return AmigaInputReading(sample:s, x:Double(stick.xAxis.value), y:Double(stick.yAxis.value), timing:nil)
            }
            var value = ClassicHIDSnapshot()
            guard classic_hid_trace_read(hidToken(s), &value) == 1 else { return nil }
            let stats = AmigaInputReading.Timing(count:Int(value.count), median:value.median_ms,
                p95:value.p95_ms, maximum:value.maximum_ms, superseded:value.superseded, discarded:value.discarded)
            return AmigaInputReading(sample:s, x:value.axes & 1 != 0 ? value.x : nil,
                y:value.axes & 2 != 0 ? value.y : nil, timing:stats)
        }
    }

    private func makeMonitorHost(scope: UUID) -> AmigaInputMonitorPanel.Host? {
        guard ready, paused, !closing, studioVisualScope == scope, mappingPanel == nil,
              configurationPanel != nil, manualViewer == nil, quickOverlay == nil else { return nil }
        let backend = classicMode
        let valid: () -> Bool = { [weak self] in
            guard let self = self else { return false }
            return self.ready && self.paused && !self.closing && self.studioVisualScope == scope &&
                self.classicMode == backend && self.mappingPanel == nil &&
                self.configurationPanel?.window?.attachedSheet?.contentViewController is AmigaInputMonitorPanel
        }
        return .init(read:{ [weak self] in
            guard valid() else { return [] }
            return self?.monitorReadings() ?? []
        }, reset:{
            guard valid(), backend else { return }
            classic_hid_trace_reset()
        })
    }

    private func makeStickHost(scope: UUID) -> AmigaStickPanel.Host? {
        guard ready, paused, !closing, studioVisualScope == scope, mappingPanel == nil,
              configurationPanel != nil, manualViewer == nil, quickOverlay == nil else { return nil }
        let backend = classicMode
        let valid: () -> Bool = { [weak self] in
            guard let self = self else { return false }
            return self.ready && self.paused && !self.closing && self.studioVisualScope == scope &&
                self.classicMode == backend && self.mappingPanel == nil &&
                self.configurationPanel?.window?.attachedSheet?.contentViewController is AmigaStickPanel
        }
        return .init(read:{ [weak self] in
            guard let self = self, valid() else { return [] }
            return self.stickReadings()
        }, profiles:{ [weak self] in
            guard let self = self, valid() else { return [nil,nil] }
            return self.stickSession.profiles
        }, apply:{ [weak self] i, correction in
            guard let self = self, valid(), !self.busy, (0..<2).contains(i) else { return false }
            self.checkSmartAssignmentBeforeResume()
            let slots = self.stickReadings()
            guard slots.indices.contains(i), let current = slots[i], let axes = current.pair,
                  self.stickSession.apply(correction,player:i,sample:current.sample,axes:axes,
                      verifiedSlot:self.smartRouting.session?.slots[i]) else { return false }
            self.resetControllerRuntime()
            self.studioReturnGate.begin()
            return true
        }, remove:{ [weak self] i in
            guard let self = self, valid() else { return }
            self.stickSession.remove(i)
            self.resetControllerRuntime()
            self.studioReturnGate.begin()
        })
    }

    // Read the same axis pair and physical D-pad used by the game. No statistics
    // sorting or synchronous HID report requests on this path.
    private func stickState(_ sample: AmigaControllerSample) -> (AmigaAxisPair,UInt32)? {
        if sample.gameController { return gcStickStates[sample.connection] }
        guard let i = hidDescriptions.firstIndex(where:{ $0.connection == sample.connection }) else { return nil }
        var x = 0.0, y = 0.0, discrete: UInt32 = 0
        guard classic_hid_stick(UInt32(i),hidDescriptions[i].id,&x,&y,&discrete) == 1,
              let pair = AmigaAxisPair(x,y) else { return nil }
        return (pair,discrete)
    }
    private func stickReadings() -> [AmigaInputReading?] {
        let samples = controllerSamples(includeStick:true)
        let slots = AmigaInputReading.slots(samples,session:smartRouting.session)
        return slots.enumerated().map { i,s in
            let pair = s.flatMap { stickState($0)?.0 }
            if let profile = stickSession.profiles[i],
               pair == nil || s.map(AmigaStickSource.init) != profile.source { stickSession.remove(i) }
            guard let sample = s else { return nil }
            return AmigaInputReading(sample:sample,x:pair?.x,y:pair?.y,timing:nil)
        }
    }
    private func calibrated(_ i: Int, _ sample: AmigaControllerSample?) -> AmigaControllerSample? {
        guard stickSession.profiles[i] != nil else { return sample }
        let state = sample.flatMap { stickState($0) }
        return stickSession.filter(i,sample,axes:state?.0,discrete:state?.1 ?? 0)
    }

    private func smartAssignHost(scope: UUID) -> AmigaSmartAssignPanel.Host? {
        guard ready, paused, !closing, studioVisualScope == scope, mappingPanel == nil,
              configurationPanel != nil, manualViewer == nil, quickOverlay == nil else { return nil }
        let backend = classicMode
        let valid: () -> Bool = { [weak self] in
            guard let self = self else { return false }
            return self.ready && self.paused && !self.closing && self.studioVisualScope == scope &&
                self.classicMode == backend && self.mappingPanel == nil &&
                self.configurationPanel?.window?.attachedSheet?.contentViewController is AmigaSmartAssignPanel
        }
        let profiles = controllerProfiles
        let fire = Int(fireUsage)
        return .init(session: smartRouting.session, sample: { [weak self] in
            guard valid() else { return [] }
            return self?.controllerSamples() ?? []
        }, identity: { [weak self] sample in
            guard valid() else { return nil }
            return self?.smartIdentity(sample)
        }, suggest: { sample, identity in
            // Legacy shared GPA keys omit the input mode. Only use the reviewed
            // digital default or the explicit session Fire binding for adapters.
            AmigaSmartProfileSuggestion.make(sample: sample, identity: identity,
                local: profiles.models[sample.model], shared: nil, hidFire: fire)?.profile
        }, family: { BlissBoxNativeInfo.name($0) }, apply: { [weak self] selection in
            guard let self = self, valid(), !self.busy else { return false }
            self.stickSession.clear()
            self.smartRouting.set(selection)
            if self.classicMode { classic_hid_trace_reset() }
            self.game.pressed.removeAll()
            self.resetControllerRuntime()
            self.studioReturnGate.begin()
            return true
        })
    }
    private func checkSmartAssignmentBeforeResume() {
        guard smartRouting.session != nil else { return }
        let samples = controllerSamples()
        var checked = smartRouting
        checked.validatePaused(samples, identity: smartIdentity)
        smartRouting = checked
    }
    private func resetControllerRuntime(){
        for i in inputRuntime.indices { inputRuntime[i].reset() }
        if classicMode { classic_hid_trace_frame(0,0) }
    }
    private var lastControllerBackendPoll:TimeInterval = -1
    private func reconcileControllerBackend(force:Bool=false){
        let now=ProcessInfo.processInfo.systemUptime
        guard force || (configuration.controllerBackendIndex==2 && now-lastControllerBackendPoll>=0.25) else{return}
        lastControllerBackendPoll=now
        if configuration.controllerBackendIndex != 0 {
            if !hidAvailable {hidAvailable=classic_hid_open() != 0}
        } else if hidAvailable {classic_hid_close();hidAvailable=false}
        let automatic=configuration.controllerBackendIndex==2
        let adapterPresent=automatic && hidAvailable && (0..<classic_hid_count()).contains { index in
            let vendor=classic_hid_vendor_id(index), product=classic_hid_product_id(index)
            return vendor==0x289b || (vendor==0x16d0 && (0x0d04...0x0d07).contains(product))
        }
        let gamepadPresent=automatic && GCController.controllers().contains{$0.extendedGamepad != nil}
        let next=configuration.useClassicHID(hidAvailable:hidAvailable,adapterPresent:adapterPresent,gamepadPresent:gamepadPresent)
        guard next != classicMode else{return}
        smartRouting.set(nil);stickSession.clear();gcStickStates.removeAll()
        gcTokens=AmigaConnectionTokens<ObjectIdentifier>();retainedPads.removeAll();hidDescriptions.removeAll()
        studioReturnGate.begin();classic_hid_trace_reset()
        classicMode=next;game.pressed.removeAll();resetControllerRuntime()
    }
    private func controllerSamples(includeStick: Bool = false)->[AmigaControllerSample]{
        reconcileControllerBackend()
        if classicMode {
            guard hidAvailable else{return []}
            let count = classic_hid_count()
            if hidDescriptions.count > Int(count) { hidDescriptions.removeLast(hidDescriptions.count - Int(count)) }
            return (0..<count).map { i in
                let index = Int(i)
                let token = classic_hid_connection_id(i)
                if index >= hidDescriptions.count || hidDescriptions[index].id != token {
                    let name = String(cString: classic_hid_name(i))
                    let vid = classic_hid_vendor_id(i), pid = classic_hid_product_id(i)
                    let model = String(format: "HID:%04X:%04X", vid, pid) + (vid == 0 || pid == 0 ? ":" + name : "")
                    let info = (token, model, "HID:" + String(token), name)
                    if index < hidDescriptions.count { hidDescriptions[index] = info }
                    else { hidDescriptions.append(info) }
                }
                let info = hidDescriptions[index]
                return AmigaControllerSample(model: info.model, connection: info.connection, name: info.name,
                    buttons: classic_hid_buttons(i), directions: classic_hid_directions(i), gameController: false)
            }
        }
        let pads = GCController.controllers()
        // Retain the previous objects through reconciliation to prevent address reuse.
        let tokens = gcTokens.reconcile(pads.map { ObjectIdentifier($0) })
        retainedPads = pads
        let captureStick = includeStick || stickSession.profiles[0] != nil || stickSession.profiles[1] != nil
        if !gcStickStates.isEmpty { gcStickStates.removeAll(keepingCapacity:true) }
        return pads.compactMap { c in
            guard let token = tokens[ObjectIdentifier(c)] else { return nil }
            guard let g=c.extendedGamepad else{return nil}
            let buttons:[GCControllerButtonInput?]=[g.buttonA,g.buttonB,g.buttonX,g.buttonY,g.leftShoulder,g.rightShoulder,g.leftTrigger,g.rightTrigger,g.leftThumbstickButton,g.rightThumbstickButton,g.buttonMenu,g.buttonOptions]
            var mask:UInt64=0
            for (i,b) in buttons.enumerated() where b?.isPressed==true {mask |= 1<<UInt64(i)}
            let name=c.vendorName ?? "GameController"
            let connection = "GC:"+String(token)
            let x = g.leftThumbstick.xAxis.value, y = g.leftThumbstick.yAxis.value
            let discrete = Controls.axes(x:g.dpad.xAxis.value,y:g.dpad.yAxis.value,fire:false)
            if captureStick, let pair = AmigaAxisPair(Double(x),Double(y)) { gcStickStates[connection] = (pair,discrete) }
            let dirs = discrete | Controls.axes(x:x,y:y,fire:false)
            return AmigaControllerSample(model:"GC:"+name+":"+c.productCategory,connection:connection,name:name,buttons:mask,directions:dirs,gameController:true)
        }
    }
    private func blissBoxIndex(_ sample:AmigaControllerSample)->UInt32? {
        // Only the paused, explicit editor may use synchronous control transfers.
        // Match connection identity again for every call, never just port index.
        guard paused,classicMode,hidAvailable,sample.blissBoxPort != nil else{return nil}
        return (0..<classic_hid_count()).first(where:{"HID:"+String(classic_hid_connection_id($0))==sample.connection})
    }
    private func readBlissBoxStatus(_ sample:AmigaControllerSample)->String{
        guard let index=blissBoxIndex(sample) else{return "Adapter unavailable; select USB HID and pause"}
        var bytes=[UInt8](repeating:0,count:5)
        let ok=bytes.withUnsafeMutableBufferPointer{classic_hid_blissbox_status(index,$0.baseAddress,5)}
        guard ok==1 else{return "Status unavailable / unsupported report • ordinary HID mapping remains available"}
        let family=bytes[2]==4 ? "GPA/4-Play Advanced class":"Bliss-Box legacy"
        let flags=bytes[1]
        let mode=(flags&1 != 0 ? "Searching":BlissBoxNativeInfo.name(bytes[0])+" ["+String(format:"0x%02X",bytes[0])+"]") +
            (flags&8 != 0 ? " • hot swap off":"")+(flags&16 != 0 ? " • UDLR":"")+(flags&64 != 0 ? " • auto-pause off":"")+(flags&128 != 0 ? " • D-pad only":"")
        return family+" • FW "+String(bytes[2])+"."+String(format:"%02d",Int(bytes[4]))+" • Port "+String(Int(bytes[3])-3)+" • "+mode
    }
    private func readBlissBoxPressure(_ sample:AmigaControllerSample)->String {
        guard let index=blissBoxIndex(sample) else{return "Adapter unavailable; select USB HID and pause"}
        var bytes=[UInt8](repeating:0,count:12)
        let ok=bytes.withUnsafeMutableBufferPointer{classic_hid_blissbox_pressure(index,$0.baseAddress,12)}
        return ok==1 ? BlissBoxNativeInfo.pressureText(bytes):"Pressure unavailable • requires a compatible controller (type 121) and FW 4.x"
    }
    private func testBlissBoxRumble(_ sample:AmigaControllerSample)->String {
        guard let index=blissBoxIndex(sample) else{return "Adapter unavailable; select USB HID and pause"}
        return classic_hid_blissbox_rumble_test(index)==1 ?
            "Finite rumble request accepted by USB • verify physical motor response":
            "Rumble unavailable • incompatible controller/firmware or USB transfer failed"
    }
    private func showControllerMapping(){
        guard !closing, configurationPanel != nil, configurationPanel?.window?.attachedSheet == nil else{return}
        if let panel=mappingPanel{panel.window?.makeKeyAndOrderFront(nil);return}
        resetControllerRuntime()
        let panel=AmigaControllerMappingWindow(profiles:controllerProfiles,hidFire:Int(fireUsage),
            sampler:{[weak self] in self?.controllerSamples() ?? []},
            saved:{[weak self] profiles in
                guard let self=self else{return};self.controllerProfiles=profiles;self.resetControllerRuntime()
                if !self.smoke && !self.audioSmoke{profiles.save(self.defaults)}
            },
            diagnose:{[weak self] sample in self?.readBlissBoxStatus(sample) ?? "Adapter unavailable"},
            pressure:{[weak self] sample in self?.readBlissBoxPressure(sample) ?? "Adapter unavailable"},
            rumble:{[weak self] sample in self?.testBlissBoxRumble(sample) ?? "Adapter unavailable"},
            closed:{[weak self] in self?.mappingPanel=nil;self?.resetControllerRuntime()})
        mappingPanel=panel;panel.window?.center();panel.showWindow(nil);panel.window?.makeKeyAndOrderFront(nil)
    }
    private func togglePause() {
        // Escape while settling is consumed, not queued for a later resume.
        if paused && (busy || status.fault != 0){return}
        if paused { checkSmartAssignmentBeforeResume() }
        paused.toggle();epoch &+= 1;game.pressed.removeAll();resetControllerRuntime();studioReturnGate.begin()
        if paused{pauseState.request(generation:pauseGeneration,inFlight:busy)}
        else{pauseState.clear()}
        refreshPauseOverlay()
        presenter.resetMotion();fpsMeter.reset();neoMeter.reset();neoRasterSample=nil;recentFPS.removeAll()
        d10Governor.reanchor();d10DrawTiming.reset();d10WorkerTiming.reset();d10HandoffTiming.reset()
        drawableTiming.reset();encodeTiming.reset()
        if paused{fpsLabel?.stringValue="  PAUSED  "}
        game.isPaused = !motionRendering || paused
        if paused {attractCapture.stop();audio?.suspend();statusLabel.stringValue="PAUSA — Esc para continuar"}
        else {audio?.resume();lastStepTime=0}
        #if PAULA_HD_RC2
        if paused {
            if studioCapture.state == .recording && studioCapture.frames>0{studioCapture.stop();syncStudioCapture()}
            studioModel.reading=nil;studioModel.status="Paused — capture stops at the last accepted packet"
        }else{
            // The paused worker may have settled one last packet. Its PCM
            // was intentionally discarded together with the old epoch.
            precondition(guestClock.boundary(epoch:epoch, settledCycles:status.cycles))
            studioModel.status="Monitoring original guest PCM"
        }
        #endif
    }
    private func tick() {
        attractCapture.expire(now:ProcessInfo.processInfo.systemUptime)
        guard ready,!closing,!paused,!busy,manualViewer==nil,quickOverlay==nil else{return}
        if let a=audio,!a.running {
            if raw4Active || a.digitalActive || outputSelectionForSession != nil {fallbackToOriginal("Audio route interrupted")}
            else {a.shutdown();audio=nil;audioError="Dispositivo de áudio interrompido";if audioSmoke {exit(5)}}
        }
        if let a=audio {
            guard a.budget.pending<a.targetFrames else{return}
        } else if !smoke {
            let now=ProcessInfo.processInfo.systemUptime
            let interval=activeVideo.interval
            if lastStepTime==0{lastStepTime=now}
            else {
                guard now>=lastStepTime+interval else{return}
                lastStepTime+=interval
                if now-lastStepTime>interval*2{lastStepTime=now}
            }
        }
        busy=true
        let packetEpoch=epoch
        let d10Measure=measureHostTiming
        var primary:UInt32=0,secondary:UInt32=0
        if window.isKeyWindow {
            let samples=controllerSamples()
            let mappings = controllerProfiles
            let fire = Int(fireUsage)
            let inputs = smartRouting.frame(samples) { s in
                mappings.models[s.model] ?? .defaults(for: s, hidFire: fire)
            }
            let neutral = smartRouting.session == nil
                ? samples.allSatisfy { $0.buttons == 0 && $0.directions == 0 }
                : inputs.allSatisfy { ($0?.sample.buttons ?? 0) == 0 && ($0?.sample.directions ?? 0) == 0 }
            let allow = studioReturnGate.allowsGameplay(allNeutral: neutral)
            if !allow { resetControllerRuntime() }
            else if classicMode {
                // Capture only the selected host inputs. The guest and port-swap path are unchanged.
                classic_hid_trace_frame(hidToken(inputs[0]?.sample),hidToken(inputs[1]?.sample))
            }
            for i in 0..<2 {
                let input = allow ? inputs[i] : nil
                let sample = allow ? calibrated(i,input?.sample) : nil
                let flags = inputRuntime[i].output(sample, profile: input?.profile,
                    frame: status.frame, frameRate: activeVideo.nominalHz)
                if i==0{primary=flags}else{secondary=flags}
            }
        } else {resetControllerRuntime()}
        let player1=Controls.combine(window.isKeyWindow ? game.keyboard:0,primary)
        let p1=swapPorts ? player1:secondary
        let p2=swapPorts ? secondary:player1
        let automated=smoke||audioSmoke
        let accelerated=smoke
        #if LOTUS_FAITHFUL
        let useSoak=fullRace && raceSmoke
        let planned:UInt32?=finishStage ? stageInput:nil
        #endif
        let racing=raceSmoke,ntsc=activeVideo == .ntsc,wantsRaw4=raw4Active || studioOwnsRaw4
        #if PAULA_HD_RC2
        let wantsStudioMonitor=studioSmoke || studioPanel?.isVisible==true
        #endif
        #if LOTUS_NC_BENCH
        let ncQueued=planned == nil ? 0:CACurrentMediaTime()
        #endif
        worker.async { [weak self] in
            let workerStart=d10Measure ? ProcessInfo.processInfo.systemUptime:0
            var packet=FramePacket()
            packet.epoch=packetEpoch
            lotus_preview_status(&packet.status)
            // GUI smoke mode alone accelerates the already validated scripted intro.
            for _ in 0..<(accelerated ? 8:1) {
                var in2=p2
                if automated {
                    let s=packet.status,f=s.frame
                    in2=0
                    if s.first_prompt != UInt64.max && f>=s.first_prompt+2 && f<s.first_prompt+5 {in2|=16}
                    if s.menu_prompt != UInt64.max && f>=s.menu_prompt+2 && f<s.menu_prompt+5 {in2|=16}
                    if racing {
                        if s.game_prompt != UInt64.max && f>=s.game_prompt+150 && f<s.game_prompt+153 {in2|=16}
                        if ntsc {
                            if s.game_prompt != UInt64.max {
                                let elapsed=f-s.game_prompt
                                if elapsed>=1250 && elapsed<1720{in2|=16}
                                if elapsed>=1390 && elapsed<1420{in2|=1}
                                if elapsed>=1500 && elapsed<1530{in2|=2}
                                if elapsed>=1750 && elapsed<1800{in2|=8}
                                if elapsed>=1950 && elapsed<2000{in2|=4}
                            }
                        }else{
                            if f>=2260 && f<2720 {in2|=16}
                            if f>=2370 && f<2400 {in2|=1}
                            if f>=2490 && f<2520 {in2|=2}
                            if f>=2720 && f<2820 {in2|=8}
                            if f>=2920 && f<3020 {in2|=4}
                        }
                    }
                }
                #if LOTUS_FAITHFUL
                if let planned {in2=planned}
                else if useSoak { in2=lotus_soak_controls(&packet.status,ntsc ? 1:0) }
                #endif
                packet.inputFlags |= in2
                #if LOTUS_NC_BENCH
                if planned != nil { packet.ncQueued=ncQueued;packet.portTime=CACurrentMediaTime() }
                #endif
                let rc=lotus_preview_step(automated ? 0:p1,in2,1)
                if !automated && rc>=0 {self?.history.append(p1,in2)}
                lotus_preview_status(&packet.status)
                if rc<0 {packet.error=String(cString:lotus_preview_fault());break}
            }
            var data=Data(count:rgbaBytes)
            let copied=data.withUnsafeMutableBytes{lotus_preview_copy_rgba($0.bindMemory(to:UInt8.self).baseAddress,rgbaBytes)}
            if copied != 0 {packet.rgba=data}
            var temp=[Int16](repeating:0,count:4096*2)
            var voices=[Float](repeating:0,count:wantsRaw4 ? 4096*4:0)
            while true {
                let n=temp.withUnsafeMutableBufferPointer{lotus_preview_audio_drain($0.baseAddress,4096)}
                if n==0 {break}
                // The accelerated smoke test discards PCM and never starts the device.
                if accelerated,let self=self{
                    for v in temp.prefix(n*2){self.diagnosticPCMHash=(self.diagnosticPCMHash ^ UInt64(UInt16(bitPattern:v))) &* 1099511628211}
                }
                if !accelerated {packet.pcm.append(contentsOf:temp.prefix(n*2))}
                if wantsRaw4 {
                    let got=voices.withUnsafeMutableBufferPointer{lotus_preview_audio_raw4_pop($0.baseAddress,n)}
                    if got != n {packet.raw4Failed=true}
                    else {
                        // Test alignment against this exact original frame block.
                        for i in 0..<n {
                            if (voices[4*i]+voices[4*i+3])*0.5 != Float(temp[2*i])/32768 ||
                               (voices[4*i+1]+voices[4*i+2])*0.5 != Float(temp[2*i+1])/32768 {
                                packet.raw4Failed=true;break
                            }
                        }
                        if !packet.raw4Failed {packet.raw4.append(contentsOf:voices.prefix(4*n))}
                    }
                }
            }
            #if PAULA_HD_RC2
            if wantsStudioMonitor,let self=self {
                if self.studioMonitor==nil{self.studioMonitor=PaulaStudioMonitor()}
                if self.studioMonitorEpoch != packetEpoch{self.studioMonitor?.reset();self.studioMonitorEpoch=packetEpoch}
                packet.studioReading=self.studioMonitor?.observe(packet.pcm)
            }else{self?.studioMonitor=nil;self?.studioMonitorEpoch=nil}
            #endif
            lotus_preview_audio_status(&packet.audioStatus)
            lotus_preview_status(&packet.status)
            if packet.status.fault != 0{packet.error=String(cString:lotus_preview_fault())}
            if accelerated{packet.pcmHash=self?.diagnosticPCMHash ?? 0}
            packet.neoRetired=lotus_preview_neo68k_retired()
            #if LOTUS_HYBRID_PREVIEW
            packet.nativeCount=lotus_native_executions()
            packet.fetchedCount=lotus_native_fetched()
            #endif
            #if LOTUS_NC_BENCH
            if packet.portTime>0 { packet.ncReady=CACurrentMediaTime() }
            #endif
            let finished=d10Measure ? ProcessInfo.processInfo.systemUptime:0
            DispatchQueue.main.async {
                if let self=self,d10Measure,packet.epoch==self.epoch,!self.paused{
                    self.d10WorkerTiming.record(finished-workerStart)
                    self.d10HandoffTiming.record(ProcessInfo.processInfo.systemUptime-finished)
                }
                self?.accept(packet)
            }
        }
    }
    private func accept(_ packet:FramePacket) {
        busy=false
        guard !closing else{return}
        status=packet.status
        #if LOTUS_NC_BENCH
        if packet.portTime>0 { ncTrace.accept(packet,CACurrentMediaTime()) }
        #endif
        if paused{pauseState.settle(generation:pauseGeneration);refreshPauseOverlay()}
        #if LOTUS_HYBRID_PREVIEW
        if packet.error == nil && packet.fetchedCount>0 && packet.nativeCount<=packet.fetchedCount {
            dashboardNativeCounts=(packet.nativeCount,packet.fetchedCount)
        }else{dashboardNativeCounts=nil}
        #endif
        raceInputs |= packet.inputFlags
        if let err=packet.error {
            #if PAULA_HD_RC2
            studioCapture.invalidate();syncStudioCapture();studioModel.reading=nil
            #endif
            closeQuickSettings(allowResume:false);attractCapture.stop();paused=true;pauseState.clear();refreshPauseOverlay();game.isPaused=true;presenter.resetMotion();audio?.suspend();statusLabel.stringValue="Motor interrompido: \(err)"
            if smoke || audioSmoke {print("GUI fault: \(err)");exit(3)}
            return
        }
        #if LOTUS_FAITHFUL
        // The real-time test advances exactly one field per packet. Compute
        // the next joystick value from the image before Metal processing.
        if finishStage {
            stageHash=(stageHash ^ UInt64(packet.inputFlags)) &* 1099511628211
            var snapshot=packet.status
            if let pixels=packet.rgba {
                stageInput=pixels.withUnsafeBytes { bytes in
                    let image=bytes.bindMemory(to:UInt8.self).baseAddress
                    lotus_stage_observe(&stage,snapshot.frame,image)
                    return lotus_stage_controls(&stage,&snapshot,image)
                }
            } else {
                guard snapshot.frame<2100 else {exit(7)}
                stageInput=lotus_soak_controls(&snapshot,0)
            }
        }
        #endif
        if packet.status.valid_image==0 || packet.epoch != epoch {presenter.resetMotion()}
        if let rgba=packet.rgba {
            guard presenter.upload(rgba,sequence:packet.status.valid_image != 0 && packet.epoch==epoch ? packet.status.frame:nil) else{
                #if PAULA_HD_RC2
                studioCapture.invalidate();syncStudioCapture();studioModel.reading=nil
                #endif
                closeQuickSettings(allowResume:false);attractCapture.stop();renderErrors+=1;paused=true;pauseState.clear();refreshPauseOverlay();game.isPaused=true;audio?.suspend()
                statusLabel.stringValue="Metal texture allocation failed"
                if smoke || audioSmoke{exit(3)}
                return
            }
            #if LOTUS_NC_BENCH
            if finishStage && packet.portTime>0 && packet.status.valid_image != 0 {
                ncPending=(packet.status.frame,packet.portTime)
            } else { ncPending=nil }
            #endif
            if !motionRendering || paused{game.draw()}
        }
        if paused || packet.epoch != epoch {return}
        if attractCapture.recording,let rgba=packet.rgba{
            attractCapture.offer(rgba,now:ProcessInfo.processInfo.systemUptime,sequence:packet.status.frame,valid:packet.status.valid_image != 0)
        }
        observeD10()
        if qualifyDisplay { sampleDisplayWindow() }
        updateFPS()
        #if PAULA_HD_RC2
        if !smoke {
            let accepted = guestClock.observe(epoch:packet.epoch, field:status.frame,
                cycles:status.cycles, produced:packet.audioStatus.frames,
                drained:packet.pcm.count/2, dropped:packet.audioStatus.dropped_frames)
            if !accepted {
                if studioCapture.state == .recording { studioCapture.invalidate();syncStudioCapture() }
                studioModel.status="Guest clock mismatch — capture unavailable"
                if audioSmoke {
                    print("AUDIO_AV_FAIL field=\(status.frame) cycles=\(status.cycles) pcm=\(packet.audioStatus.frames) block=\(packet.pcm.count/2) expected=\(guestClock.expectedFrames(at:status.cycles))")
                    fflush(stdout);exit(5)
                }
            }
        }
        if let reading=packet.studioReading{studioModel.reading=reading;studioReadings+=1}
        if studioCapture.state == .recording {
            if packet.audioStatus.dropped_frames != 0 ||
                (studioCapture.includesRaw4 && (packet.raw4Failed || packet.raw4.count != packet.pcm.count*2)) {
                studioCapture.invalidate()
            }else{
                if studioSmoke {
                    let n=min(packet.pcm.count,(studioCapture.maximumFrames-studioCapture.frames)*2)
                    for x in packet.pcm.prefix(n){studioSmokeHash=(studioSmokeHash ^ UInt64(UInt16(bitPattern:x))) &* 1099511628211}
                    studioSmokeSamples+=n
                }
                studioCapture.append(packet.pcm,raw4:packet.raw4)
            }
            syncStudioCapture()
        }
        #endif
        if raw4Active && (packet.raw4Failed || packet.raw4.count != packet.pcm.count*2) {
            fallbackToOriginal("RAW4 alignment lost")
        }
        if let a=audio {
            do {try a.enqueue(packet.pcm,raw4:packet.raw4)}
            catch {
                if raw4Active || a.digitalActive {
                    fallbackToOriginal("Enhanced audio scheduling failed")
                    do {try audio?.enqueue(packet.pcm)} catch {audio?.shutdown();audio=nil;audioError=String(describing:error)}
                }else{a.shutdown();audio=nil;audioError=String(describing:error);if audioSmoke {exit(5)}}
            }
        }
        #if PAULA_HD_RC2
        if raw4Active,let peaks=audio?.spatialPeaks {
            let now=ProcessInfo.processInfo.systemUptime
            if now-lastVoiceReading>=0.25 {
                raw4Levels=(0..<4).map{String(format:"%.1f dB",20*log10(Double(max(peaks[$0],0.001))))}.joined(separator:" / ")
                lastVoiceReading=now
            }
        }
        if studioModel.renderer != (audio?.rendererName ?? "Unavailable"){refreshAudioMenu()}
        if studioSmoke || spatialSmoke || studioPanel?.isVisible==true{
            let now=ProcessInfo.processInfo.systemUptime
            if now-lastRouteReading>=0.25{
                studioModel.route=audio?.routeReading();studioModel.bufferReading=audio?.bufferReading();lastRouteReading=now
                studioModel.guestClock=guestClock.reading
                if studioModel.route != nil{studioRouteReadings+=1}
            }
        }
        #endif
        let sound=audio.map{"\(audioBackend) • \($0.rendererName) • 48 kHz • fila \($0.budget.pending)"} ?? (audioError==nil ? "sem áudio":"áudio indisponível")
        let controllerStatus=classicMode ? (hidAvailable ? "HID \(classic_hid_count())" : "HID indisponível") : "GC \(GCController.controllers().count)"
        #if LOTUS_HYBRID_PREVIEW
        let ratio=packet.fetchedCount>0 ? Double(packet.nativeCount)*100/Double(packet.fetchedCount):0
        let cpuStatus=activeEngine == .hybrid ? String(format:"ARM64 %.1f%%",ratio):"Musashi Compatibility"
        let cpuDiagnostic=" engine=\(activeEngine.rawValue) native=\(packet.nativeCount) fetched=\(packet.fetchedCount)"
        let nativeOK=packet.fetchedCount>0 && (activeEngine == .hybrid ? packet.nativeCount>0 && packet.nativeCount<=packet.fetchedCount:packet.nativeCount==0)
        #else
        let cpuStatus=activeEngine == .t3 ? "NEO68K 68000 T3" : (activeEngine == .rc1 ? "NEO68K RC1" : activeEngine.title)
        let cpuDiagnostic=" engine=\(activeEngine.rawValue) neoRetired=\(packet.neoRetired)"
        #if LOTUS_FAITHFUL
        let nativeOK=[AmigaCPUEngine.rc1,.t3,.faithful].contains(activeEngine) ? packet.neoRetired>0 : packet.neoRetired==0
        #else
        let nativeOK=(activeEngine == .rc1 || activeEngine == .t3) ? packet.neoRetired>0 : packet.neoRetired==0
        #endif
        #endif
        statusLabel.stringValue="\(cpuStatus)  •  \(activeVideo.shortName)  •  frame \(status.frame)  •  disco \(status.disk_reads)  •  \(status.valid_image != 0 ? "vídeo":"modo não suportado / transição")  •  \(controllerStatus)  •  \(sound)"
        if !configuration.showDiagnostics {statusLabel.stringValue="\(activeEngine.title) • \(activeVideo.shortName) • \(presenter.mode.name)"}
        if attractCapture.recording{statusLabel.stringValue += " • CAPTURE \(attractCapture.frames.count)/\(LotusAttractCapture.maxFrames)"}
        if audioSmoke && status.frame>=800 && !smokePaused {
            smokePaused=true;togglePause()
            precondition(audio?.budget.pending==0 && !pauseOverlay.isHidden && pauseState.phase == .paused)
            let frozen=status.frame
            DispatchQueue.main.asyncAfter(deadline:.now()+0.12){[weak self] in
                guard let self=self else{return}
                precondition(self.status.frame==frozen && self.paused && !self.busy && !self.pauseOverlay.isHidden)
                self.togglePause()
                if self.qualifyDisplay {
                    self.qualification.begin(field: self.status.frame, pacing: self.presenter.d7Pacing)
                    self.sampleDisplayWindow()
                }
                precondition(!self.paused && self.pauseOverlay.isHidden && self.game.pressed.isEmpty)
                print("PASS: actual game pause overlay, frozen field, audio queue flush and resume")
                fflush(stdout)
            }
            return
        }
        if audioSmoke && status.frame>=(raceSmoke ? raceLimit:(activeVideo == .ntsc ? 1300:1120)) {
            guard let a=audio else{exit(5)}
            let q=a.budget
            if spatialSmoke{
                guard raw4Active,a.spatialActive else{exit(5)}
                worker.sync{lotus_preview_audio_raw4_stop()};raw4Active=false
            }
            print("AUDIO_GUI_SMOKE frame=\(status.frame) presented=\(draws) errors=\(renderErrors) gamePrompt=\(status.game_prompt) pcm=\(packet.audioStatus.frames) nonzero=\(packet.audioStatus.nonzero_frames) coreDrops=\(packet.audioStatus.dropped_frames) scheduled=\(q.scheduled) completed=\(q.completed) peak=\(q.peak) rejected=\(q.rejected) flushed=\(q.flushed) pause=\(smokePaused)\(cpuDiagnostic)")
            fflush(stdout)
            let ok=draws>0 && renderErrors==0 && status.game_prompt != UInt64.max && packet.audioStatus.nonzero_frames>0 && packet.audioStatus.dropped_frames==0 && q.completed>0 && q.rejected==0 && q.peak<=q.limit && smokePaused && nativeOK
            if raceSmoke{
                #if LOTUS_NC29
                print("NC_COMPAT version=29")
                #elseif LOTUS_NC28
                print("NC_COMPAT version=28")
                #endif
                print("REALTIME_RACE valid=\(status.valid_frames) inputs=\(raceInputs) timing=\(activeVideo.rawValue)")
                #if LOTUS_FAITHFUL
                if finishStage {
                    print("STAGE_RESULT firstFinish=\(stage.firstFinish) finishFields=\(stage.finishFields) commands=\(String(stageHash,radix:16))")
                    guard stage.finishFields>=60,status.valid_frames>4000,status.frame==raceLimit,raceInputs==23 else{exit(7)}
                } else {
                    guard status.valid_frames>1500,raceInputs==31 else{exit(7)}
                    if fullRace && (status.valid_frames<=4000 || status.frame != raceLimit){exit(7)}
                }
                #else
                guard status.valid_frames>1500,raceInputs==31 else{exit(7)}
                #endif
            }
            // Preserve the display result while independently retiring audio.
            // A slow host must never turn a failed cadence test into a pass.
            var displayPassed = !displaySmoke
            if displaySmoke && qualifyDisplay {
                sampleDisplayWindow()
                print(qualification.report(pacing: presenter.d7Pacing, field: status.frame))
                fflush(stdout)
            }
            if displaySmoke && recentFPS.count>=3 {
                let rates=(recentFPS.map{$0.0}.reduce(0,+)/Double(recentFPS.count),recentFPS.map{$0.1}.reduce(0,+)/Double(recentFPS.count))
                let target=Double(game.preferredFramesPerSecond)
                print("D10_RUNTIME \(d10Summary)")
                print("D9_RUNTIME \(presenter.d7PacingSummary) | \(presenter.d9BloomSummary) | \(presenter.d8ScratchSummary)")
                print("D12_RUNTIME \(presenter.d12OutputSummary) | visible \(window.occlusionState.contains(.visible)) | drawable \(Int(game.drawableSize.width))x\(Int(game.drawableSize.height)) | headroom \(presenter.d7Headroom)")
                print("REALTIME_DISPLAY timing=\(activeVideo.rawValue) target=\(target) render=\(rates.0) fields=\(rates.1) samples=\(fpsSamples) overlay=\(!fpsLabel.isHidden) motionPairs=\(presenter.compensatedPairs)")
                let rateOK=abs(rates.1-1/activeVideo.interval)<3 && rates.0>5 && rates.0<=target+5
                if qualifyDisplay {
                    print("D13_GATES engine=\(activeEngine.rawValue) nominal=\(1/activeVideo.interval) rateOK=\(rateOK) audioOK=\(ok) recent=\(recentFPS.count)")
                    fflush(stdout)
                }
                displayPassed = rateOK && fpsSamples>0 && !fpsLabel.isHidden
                if activeVideo == .enhanced && configuration.motionEnabled(for:activeVideo){
                    let motionOK=DisplayD10SmokeGate.motionQualified(compensatedPairs:presenter.compensatedPairs,tier:presenter.d10Tier,downgrades:d10Governor.down,reducedDraws:presenter.d10ReducedDraws,policyViolations:presenter.d10PolicyViolations)
                    print("D10_MOTION_GATE flowPairs=\(presenter.compensatedPairs) reducedDraws=\(presenter.d10ReducedDraws) violations=\(presenter.d10PolicyViolations) pass=\(motionOK)")
                    fflush(stdout)
                    displayPassed = displayPassed && motionOK
                }
            }
            if spatialSmoke && ok {print("AUDIO_SPATIAL_PASS renderer="+a.rendererName+" raw4Aligned=1 muted=1");fflush(stdout)}
            #if PAULA_HD_RC2
            if studioSmoke || spatialSmoke {
                let b=a.bufferReading()
                guard ok,b.completionFrames==q.completed,b.completionFrames>0,
                      b.profile==selectedBufferProfile,b.targetFrames<=a.budget.limit,
                      b.prefillFrames<=b.targetFrames else{exit(5)}
                print("AUDIO_BUFFER_PASS profile=\(b.profile.rawValue) target=\(b.targetFrames) prefill=\(b.prefillFrames) empty=\(b.emptyQueueEvents) raises=\(b.increases) reductions=\(b.decreases) meanPendingMs=\(b.observedMilliseconds) min=\(b.minimumPendingFrames ?? -1) max=\(b.maximumPendingFrames) observedCompleted=\(b.completionFrames)")
            }
            if studioSmoke {
                guard ok,a.digitalActive,studioReadings>0,let pcm=try? studioCapture.completedPCM(),pcm.count==studioSmokeSamples else{exit(5)}
                var hash:UInt64=1469598103934665603
                for x in pcm{hash=(hash ^ UInt64(UInt16(bitPattern:x))) &* 1099511628211}
                guard hash==studioSmokeHash,let raw=try? studioCapture.completedRaw4(),raw.count==pcm.count*2 else{exit(5)}
                guard studioRouteReadings>0,let route=studioModel.route,let id=selectedPaulaOutput,
                      route.device?.id==id,PaulaAudioRoutes.defaultOutputID()==id else{exit(5)}
                print("AUDIO_ROUTE_PASS readings=\(studioRouteReadings) rate=\(route.formatRate ?? 0) channels=\(route.formatChannels) queueMs=\(route.queuedMilliseconds) limitMs=\(route.queueLimitMilliseconds) presentationMs=\(route.presentationMilliseconds ?? -1) defaultUnchanged=1")
                print("AUDIO_STUDIO_PASS readings=\(studioReadings) capturedFrames=\(pcm.count/2) raw4Samples=\(raw.count) exact=1 muted=1")
            }
            #endif
            // No further work can be scheduled in this terminal test. The
            // synchronous worker call runs only after its packet returned.
            #if PAULA_HD_RC2
            let captureStopped = !raw4Active && !studioOwnsRaw4 && studioCapture.state != .recording
            let producerStopped = !busy && captureStopped && worker.sync { lotus_preview_audio_finish() != 0 }
            a.shutdown()
            let retired = a.budget
            let clock = guestClock.reading
            guard guestClock.retire(epoch:epoch,producerStopped:producerStopped,
                    captureStopped:captureStopped,graphStopped:a.graphStopped,scheduled:retired.scheduled,
                    completed:retired.completed,flushed:retired.flushed,pending:retired.pending,
                    rejected:retired.rejected),clock.boundaries==1,clock.stale==0,
                    clock.frames==packet.audioStatus.frames,clock.packets>0 else {
                print("AUDIO_RETIRE_FAIL producer=\(producerStopped) tap=\(captureStopped) graph=\(a.graphStopped) pcm=\(clock.frames) scheduled=\(retired.scheduled) faults=\(clock.faults)")
                fflush(stdout);exit(5)
            }
            print("AUDIO_AV_PASS packets=\(clock.packets) pcm=\(clock.frames) maxSampleError=\(clock.maxSampleError) faults=\(clock.faults) resumes=\(clock.boundaries) completed=\(retired.completed) discarded=\(retired.flushed) pending=\(retired.pending) retired=1")
            #else
            a.shutdown()
            #endif
            #if LOTUS_NC_BENCH
            if finishStage { ncTrace.dump() }
            #endif
            if displaySmoke { print("REALTIME_GATE passed=\(displayPassed)") }
            fflush(stdout)
            if !displayPassed { exit(8) }
            exit(ok ? 0:6)
        }
        if raceSmoke && status.frame>=raceLimit {
            let drained=worker.sync{lotus_preview_audio_finish() != 0}
            print("AUDIO_PARITY hash="+String(packet.pcmHash,radix:16)+" drained="+String(drained))
            print("RACE_GUI_SMOKE frame=\(status.frame) valid=\(status.valid_frames) presented=\(draws) errors=\(renderErrors) gamePrompt=\(status.game_prompt) inputs=\(raceInputs) pcm=\(packet.audioStatus.frames) nonzero=\(packet.audioStatus.nonzero_frames) drops=\(packet.audioStatus.dropped_frames)\(cpuDiagnostic)")
            fflush(stdout)
            exit(status.valid_frames>1500 && draws>100 && renderErrors==0 && raceInputs==31 && packet.audioStatus.nonzero_frames>0 && packet.audioStatus.dropped_frames==0 && nativeOK && drained ? 0:7)
        }
        if smoke && !raceSmoke && status.frame>=(activeVideo == .ntsc ? 1300:1120) {
            print("GUI_SMOKE frame=\(status.frame) valid=\(status.valid_frames) presented=\(draws) errors=\(renderErrors) gamePrompt=\(status.game_prompt)\(cpuDiagnostic)")
            fflush(stdout)
            let ok=status.valid_frames>0 && draws>0 && renderErrors==0 && status.game_prompt != UInt64.max && nativeOK
            if displaySmoke{
                print("DISPLAY_SMOKE timing=\(activeVideo.rawValue) target=\(game.preferredFramesPerSecond) samples=\(fpsSamples) overlay=\(!fpsLabel.isHidden) \(fpsLabel.stringValue)")
                guard fpsSamples>0,configuration.fpsVisible,!fpsLabel.isHidden,game.preferredFramesPerSecond==configuration.preferredFPS(screenMaximum:window.screen?.maximumFramesPerSecond ?? NSScreen.main?.maximumFramesPerSecond ?? 60,activeVideo:activeVideo) else{exit(8)}
            }
            if fullscreenSmoke && ok {
                guard window.styleMask.contains(.fullScreen),gameOnly else{exit(8)}
                fullscreenTestFinishing=true;timer?.invalidate();toggleFullScreen()
                return
            }
            exit(ok ? 0:4)
        }
        // Refill audio immediately when there is budget, instead of waiting
        // a full timer period after each completed emulation field.
        if audio != nil && !smoke{tick()}
    }
    private var d8ForcedSDR=false
    private func configureD7Output(_ view:MTKView) -> Bool {
        guard let layer=view.layer as? CAMetalLayer else{return true}
        if adaptiveDrawables, let screen=view.window?.screen {
            let options=presenter.displayOptions
            if let count=LotusDrawablePool.change(enabled:true,idle:presenter.d7Idle,
                synchronized:layer.displaySyncEnabled,screenHz:screen.maximumFramesPerSecond,
                requestedHz:view.preferredFramesPerSecond,
                lowLatency:!options.adaptiveQueue && options.queueDepth==1,current:layer.maximumDrawableCount) {
                layer.maximumDrawableCount=count
            }
        }
        let available=Double(view.window?.screen?.maximumExtendedDynamicRangeColorComponentValue ?? 1)
        presenter.d7Headroom=DisplayD7Settings.headroom(requested:true,available:available)
        let potential=Double(view.window?.screen?.maximumPotentialExtendedDynamicRangeColorComponentValue ?? 1)
        let useEDR=presenter.d7Settings.edrRequested && (presenter.d10Tier?.allowEDR ?? true) && !d8ForcedSDR && potential.isFinite && potential>1
        let format:MTLPixelFormat=useEDR ? .rgba16Float:.bgra8Unorm
        // Never change a drawable format while previously submitted buffers are active.
        if view.colorPixelFormat != format{
            guard presenter.d7Idle else{return false}
            view.colorPixelFormat=format
            layer.colorspace=CGColorSpace(name:useEDR ? CGColorSpace.extendedLinearSRGB:CGColorSpace.sRGB)
            layer.wantsExtendedDynamicRangeContent=useEDR
        }
        if view.colorPixelFormat != .rgba16Float{presenter.d7Headroom=1}
        return true
    }
    func draw(in view:MTKView) {
        let start=measureHostTiming ? ProcessInfo.processInfo.systemUptime:0
        defer {
            if measureHostTiming,!paused { d10DrawTiming.record(ProcessInfo.processInfo.systemUptime-start) }
            if qualifyDisplay { sampleDisplayWindow() }
        }
        guard configureD7Output(view) else{return}
        guard presenter.canSubmit else{presenter.noteBackpressure();return}
        let measure=measureHostTiming && !paused
        let before=measure ? ProcessInfo.processInfo.systemUptime:0
        #if LOTUS_NC_BENCH
        let ncField=ncPending?.0
        let ncBegin=ncField == nil ? 0:CACurrentMediaTime()
        #endif
        let descriptor=view.currentRenderPassDescriptor
        let frame=descriptor == nil ? nil:view.currentDrawable
        #if LOTUS_NC_BENCH
        let ncAcquired=ncField == nil ? 0:CACurrentMediaTime()
        #endif
        let acquired=measure ? ProcessInfo.processInfo.systemUptime:0
        if measure{drawableTiming.record(acquired-before)}
        guard let pass=descriptor,let drawable=frame else{return}
        defer {if measure{encodeTiming.record(ProcessInfo.processInfo.systemUptime-acquired)}}
        do{
            #if LOTUS_NC_BENCH
            // First submitted drawable after the field upload, in Core Animation time.
            if let (field,port)=ncPending {
                ncPending=nil
                let sink=ncTrace,submit=CACurrentMediaTime()
                drawable.addPresentedHandler { shown in
                    sink.presented(field,port,submit,shown.presentedTime)
                }
            }
            #endif
            try presenter.encode(pass,width:drawable.texture.width,height:drawable.texture.height,present:drawable){[weak self] ok in
                guard let self=self,!self.closing else{return}
                if ok{self.draws+=1}
                else{self.renderErrors+=1;self.statusLabel?.stringValue="Metal rendering failed"}
            }
            #if LOTUS_NC_BENCH
            if let f=ncField { ncTrace.draw(f,ncBegin,ncAcquired,CACurrentMediaTime()) }
            #endif
        }catch {
            renderErrors+=1
            if view.colorPixelFormat == .rgba16Float{
                d8ForcedSDR=true
                statusLabel?.stringValue="EDR unavailable — SDR fallback"
            }else{statusLabel?.stringValue="Erro Metal: \(error)"}
        }
    }
    func mtkView(_ view:MTKView,drawableSizeWillChange size:CGSize) {}
    private func sampleDisplayWindow() {
        guard qualification.started else { return }
        let visible = window.isVisible && !window.isMiniaturized && window.occlusionState.contains(.visible)
        qualification.observe(visible: visible, focused: window.isKeyWindow && NSApp.isActive,
                              width: Int(game.drawableSize.width), height: Int(game.drawableSize.height),
                              pacing: presenter.d7Pacing)
    }
    func windowDidChangeOcclusionState(_ notification: Notification) {
        if qualifyDisplay { sampleDisplayWindow() }
    }
    func windowDidChangeScreen(_ notification:Notification){
        if qualifyDisplay { qualification.screenChanged() }
        d8ForcedSDR=false;if game != nil{updatePresentationRate()}
    }
    func windowDidResignKey(_ notification:Notification) {game?.pressed.removeAll();resetControllerRuntime()}
    func windowWillClose(_ notification:Notification) {closing=true;manualViewer?.close();closeQuickSettings(allowResume:false);interfaceHost.close();mappingPanel?.close();configurationPanel?.close();timer?.invalidate();audio?.shutdown();if raw4Active || studioOwnsRaw4{worker.sync{lotus_preview_audio_raw4_stop()};raw4Active=false;studioOwnsRaw4=false};classic_hid_close();NSApp.terminate(nil)}
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool {true}
}
@main struct PreviewMain {
    static func main() {
        let args=CommandLine.arguments
        // Fail closed on misspelled qualification options. A mistaken
        // --manual-test previously fell through into normal application
        // startup, which can create a live audio graph. Reject before
        // allocating AppKit/Metal/audio or resolving a private game path.
        #if LOTUS_FAITHFUL
        if args.contains("--finish-stage") && (!args.contains("--pal") || args.contains("--full-race") ||
            args.filter({$0.hasSuffix("-test")}) != ["--realtime-race-test"]) {
            fputs("--finish-stage requires --pal --realtime-race-test alone.\n",stderr)
            exit(2)
        }
        if args.contains("--full-race") && args.filter({$0.hasSuffix("-test")}) != ["--realtime-race-test"] {
            fputs("--full-race requires --realtime-race-test alone.\n",stderr)
            exit(2)
        }
        #endif
        let supportedTests:Set<String> = [
            "--audio-smoke-test", "--audio-test", "--backup-test",
            "--configuration-test", "--display-smoke-test",
            "--fullscreen-smoke-test", "--hid-test", "--input-test",
            "--manual-reader-test", "--metal-test", "--quick-settings-test",
            "--race-smoke-test", "--realtime-display-test",
            "--realtime-race-test", "--smoke-test", "--sparkle-install-test",
            "--spatial-audio-smoke-test", "--studio-audio-smoke-test",
            "--update-test"
        ]
        if let unknown=args.dropFirst().first(where:{
            $0.hasPrefix("--") && $0.hasSuffix("-test") && !supportedTests.contains($0)
        }) {
            fputs("Unknown qualification option: \(unknown). Refusing normal startup.\n",stderr)
            exit(2)
        }
        do {
            let evidence = args.contains("--display-evidence")
            if evidence && !DisplayQualification.accepts(Array(args.dropFirst())) {
                print("D13_USAGE use the fixed windowed evidence matrix in check-d12-realtime.py")
                exit(2)
            }
            #if LOTUS_ARK_AUDIO_QUALIFICATION
            // Restrict the standalone binary to explicit local qualification modes.
            // This binary must never become a second installed application.
            let selfTests:Set<String>=["--update-test","--configuration-test","--backup-test","--quick-settings-test","--input-test","--metal-test","--audio-test","--hid-test"]
            let testOnly=args.count==2 && selfTests.contains(args[1])
            let raceOnly=args.contains("--race-smoke-test") &&
                args.dropFirst().filter({!$0.hasPrefix("--")}).count==1 &&
                !args.contains("--audio-smoke-test") && !args.contains("--realtime-race-test") &&
                !args.contains("--realtime-display-test") && !args.contains("--fullscreen-smoke-test") &&
                !args.contains("--display-smoke-test")
            let modes=["--spatial-audio-smoke-test","--studio-audio-smoke-test","--paula-studio-private"]
            let chosen=modes.filter{args.contains($0)}
            let bufferFlags=PaulaBufferProfile.allCases.map{"--buffer="+$0.rawValue}
            var allowed:Set<String>=Set(modes+["--pal","--ntsc-force","--cpu-hybrid","--cpu-musashi","--cpu-rc1","--cpu-t3","--cpu-68010","--cpu-68020","--windowed"]+bufferFlags)
            #if LOTUS_FAITHFUL
            allowed.insert("--cpu-faithful")
            #endif
            if chosen.count==1 && chosen[0] != "--paula-studio-private" {
                allowed.insert("--realtime-race-test")
            }
            let audioOnly=chosen.count==1 && args.dropFirst().filter({!$0.hasPrefix("--")}).count==1 &&
                args.dropFirst().filter({$0.hasPrefix("--")}).allSatisfy{allowed.contains($0)} &&
                args.filter({$0.hasPrefix("--buffer=")}).count<=1
            #if LOTUS_FAITHFUL
            let packagedTester=Bundle.main.bundleIdentifier=="com.retroshoppt.ultimatelotus2.faithful"
            #else
            let packagedTester=Bundle.main.bundleIdentifier=="com.retroshoppt.ultimatelotus2.progressive"
            #endif
            guard packagedTester || testOnly || raceOnly || audioOnly || evidence else{print("ARK qualification requires an explicit private test or Studio session");exit(2)}
            #endif
            if args.contains("--update-test"){
                AmigaUpdateCheck.selfTest();PrivateGameData.selfTest()
                #if LOTUS_SPARKLE
                UltimateSparkleUpdates.selfTest()
                #endif
                exit(0)
            }
            #if LOTUS_SPARKLE
            if args.contains("--sparkle-probe") || args.contains("--sparkle-install-test"){
                guard PreviewBuild.updatesAllowed else{print("Update channels disabled in Studio candidate");exit(9)}
                guard let folder=args.dropFirst().first(where:{!$0.hasPrefix("--")}) else{exit(9)}
                let install=args.contains("--sparkle-install-test")
                let app=NSApplication.shared;app.setActivationPolicy(.accessory)
                let updates=UltimateSparkleUpdates(settings:UserDefaults(suiteName:"UltimateLotus2.UpdaterTest")!)
                updates.start(folder:URL(fileURLWithPath:folder,isDirectory:true),probe:!install,installTest:install){ok in if !ok{exit(9)}}
                DispatchQueue.main.asyncAfter(deadline:.now()+60){print("SPARKLE_TEST_TIMEOUT");fflush(stdout);exit(9)}
                withExtendedLifetime(updates){app.run()}
                exit(0)
            }
            #endif
            if args.contains("--quick-settings-test"){InterfaceQuickOverlay.selfTest();LotusInterfaceSession.selfTest();exit(0)}
            if args.contains("--manual-reader-test"){
                let catalogue=try LotusManualCatalogue.load()
                let testDefaults=UserDefaults(suiteName:"UltimateLotus2.ManualTest."+UUID().uuidString)!
                let app=NSApplication.shared;app.setActivationPolicy(.accessory)
                let viewer=LotusManualWindow(catalogue:catalogue,defaults:testDefaults,closed:{})
                viewer.showWindow(nil)
                DispatchQueue.main.asyncAfter(deadline:.now()+0.5){viewer.testAllLanguages{ok in fflush(stdout);exit(ok ? 0:11)}}
                DispatchQueue.main.asyncAfter(deadline:.now()+90){print("Manual reader test timed out");fflush(stdout);exit(12)}
                withExtendedLifetime(viewer){app.run()}
                exit(0)
            }
            if args.contains("--backup-test"){try LotusSettingsBackup.selfTest();exit(0)}
            if args.contains("--configuration-test"){try LotusVisualAdapter.selfTest();try AmigaGameConfiguration.selfTest();try LotusGameArchive.selfTest();LotusArchiveReaderWindow.selfTest();AmigaConfigurationWindow.selfTest();exit(0)}
            if args.contains("--input-test"){Controls.selfTest();AmigaControllerRuntime.selfTest();AmigaControllerMappingWindow.selfTest();exit(0)}
            if args.contains("--audio-test"){try HostPCMOutput.selfTest();exit(0)}
            if args.contains("--hid-test"){exit(classic_hid_self_test() != 0 ? 0:1)}
            let presenter=try Presenter()
            if args.contains("--metal-test"){try presenter.selfTest();exit(0)}
            let realtimeRace=args.contains("--realtime-race-test")
            let raceSmoke=args.contains("--race-smoke-test")||realtimeRace
            let fullscreenSmoke=args.contains("--fullscreen-smoke-test")
            let realtimeDisplay=args.contains("--realtime-display-test")||realtimeRace
            let displaySmoke=args.contains("--display-smoke-test")||realtimeDisplay
            let smoke=args.contains("--smoke-test")||args.contains("--race-smoke-test")||fullscreenSmoke||args.contains("--display-smoke-test")
            let audioSmoke=args.contains("--audio-smoke-test")||args.contains("--spatial-audio-smoke-test")||args.contains("--studio-audio-smoke-test")||realtimeDisplay
            if (args.contains("--spatial-audio-smoke-test") || args.contains("--studio-audio-smoke-test")) && smoke{
                fputs("Spatial audio smoke requires non-accelerated playback.\n",stderr);exit(2)
            }
            let defaults=UserDefaults(suiteName:PreviewBuild.preferencesSuite)!
            let automated=smoke||audioSmoke
            var config=automated ? AmigaGameConfiguration():AmigaGameConfiguration.loadForProgressiveLaunch(defaults,neoAvailable:lotus_preview_neo68k_available() != 0)
            if automated && args.contains("--max-performance") {
                let host=InterfaceSetupHost(metalDevice:presenter.device.name,maximumFPS:NSScreen.main?.maximumFramesPerSecond ?? 60,neon:DisplayTextureHistory.neonAvailable)
                config=InterfaceSetupPreset.maxPerformance.applying(to:config,host:host)
                print("MAX_PERFORMANCE \(host.summary) adaptiveQueue=\(config.displayOptions.adaptiveQueue) protection=\(config.displayOptions.d10RealtimeProtection)")
            }
            let timingFlags=["--pal","--ntsc-force","--ntsc-enhanced"].filter{args.contains($0)}
            if timingFlags.count>1{throw ConfigurationError.conflictingTiming}
            if args.contains("--ntsc-force"){config.selectVideo(.ntsc)}
            if args.contains("--ntsc-enhanced"){config.selectVideo(.enhanced)}
            if args.contains("--pal"){config.selectVideo(.pal)}
            if let option=args.first(where:{$0.hasPrefix("--fps=")}){
                guard let fps=Int(option.dropFirst(6)),AmigaGameConfiguration.frameRates.contains(fps) else{throw ConfigurationError.invalidFPS}
                config.presentationFPS=fps
            }
            if args.contains("--promotion-enhanced"){config.promotionEnhanced=true}
            if args.contains("--no-promotion-enhanced"){config.promotionEnhanced=false}
            if args.contains("--show-fps")||args.contains("--fps-trace")||displaySmoke{config.showFPS=true}
            // Explicit optional display qualification flags. Automated
            // smoke tests use isolated settings, not the user preferences.
            let displayFilter=args.first(where:{$0.hasPrefix("--display-filter=")})
            if args.contains("--display-integer") || args.contains("--display-reuse") || args.contains("--display-low-latency") || args.contains("--display-telemetry") || args.contains("--display-adaptive") || args.contains("--display-adaptive-quality") || displayFilter != nil {
                var options=config.displayOptions
                if args.contains("--display-integer"){options.integerScaling=true}
                if args.contains("--display-reuse"){options.exactTextureReuse=true}
                if args.contains("--display-low-latency"){options.queueDepth=1;options.adaptiveQueue=false}
                if args.contains("--display-adaptive"){options.adaptiveQueue=true}
                if args.contains("--display-adaptive-quality"){options.adaptiveQuality=true}
                if let filter=displayFilter{
                    let value=String(filter.dropFirst("--display-filter=".count))
                    if let choice=["legacy":DisplayScaleFilter.legacy,"nearest":.nearest,"bilinear":.bilinear,"bicubic":.bicubic,"lanczos2":.lanczos2,"lanczos3":.lanczos3][value]{options.scaleFilter=choice}
                    else{throw ConfigurationError.invalidFPS}
                }
                if args.contains("--display-telemetry"){options.telemetry=true;config.showFPS=true}
                config.displayEngine=options
            }
            if let option=args.first(where:{$0.hasPrefix("--mask=")}){
                guard let m=CRTMask.allCases.first(where:{$0.key==String(option.dropFirst(7))}) else{throw ConfigurationError.invalidMask}
                config.shadowMask=m.rawValue
            }
            if let option=args.first(where:{$0.hasPrefix("--mask-strength=")}){
                guard let strength=Double(option.dropFirst(16)),strength.isFinite,(0...1).contains(strength) else{throw ConfigurationError.invalidMask}
                config.maskStrength=strength
            }
            if let option=args.first(where:{$0.hasPrefix("--mask-pitch=")}){
                guard let pitch=Int(option.dropFirst(13)),(0...3).contains(pitch) else{throw ConfigurationError.invalidMask}
                config.maskPitch=pitch
            }
            if args.contains("--mask-no-compensation"){config.maskCompensation=false}
            if args.contains("--soft-picture"){config.softPicture=true}
            if args.contains("--smooth-motion"){config.smoothMotion=true}
            if args.contains("--no-smooth-motion"){config.smoothMotion=false}
            var recovery:LotusCheckpoint?
            if !automated,let flag=args.dropFirst().first(where:{$0.hasPrefix("--lotus-checkpoint=")}){
                guard let id=UUID(uuidString:String(flag.dropFirst("--lotus-checkpoint=".count))) else{throw LotusCheckpoint.Failure.invalid}
                let entry=try LotusCheckpoint.read(LotusCheckpoint.find(id))
                guard entry.id==id,entry.engine.available(hybrid:PreviewBuild.hybridAvailable,neo:AmigaCPUEngine.neoLinked)
                    else{throw LotusCheckpoint.Failure.invalid}
                recovery=entry;config.engine=entry.engine;config.selectVideo(entry.video)
            }
            let engine=try AmigaCPUEngine.resolve(Array(args.dropFirst()),preferred:config.engine,hybridAvailable:PreviewBuild.hybridAvailable,automated:automated,neoAvailable:lotus_preview_neo68k_available() != 0)
            // Preserve a user's explicit CPU preference; show the actual engine.
            config.engine=engine
            let explicitPath=args.dropFirst().first{!$0.hasPrefix("--")}
            let sibling=Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("reference.adf")
            let supplied=Bundle.main.url(forResource:"reference",withExtension:"adf") ?? (PrivateGameData.valid(sibling) ? sibling:nil)
            let bundledPath=PrivateGameData.resolve(bundled:supplied,persist:!automated)?.path
            let path=explicitPath ?? bundledPath
            // A private packaged game opens directly, with an explicit windowed override.
            let directStart=explicitPath==nil && bundledPath != nil && !automated
            let fullscreen=fullscreenSmoke || (!args.contains("--windowed") && (args.contains("--fullscreen") || (directStart && !PreviewBuild.updatesAllowed)))
            let app=NSApplication.shared;app.setActivationPolicy(evidence ? .accessory : .regular)
            let delegate=PreviewApp(presenter:presenter,path:path,smoke:smoke,audioSmoke:audioSmoke,raceSmoke:raceSmoke,configuration:config,activeEngine:engine,defaults:defaults,startFullscreen:fullscreen,fullscreenSmoke:fullscreenSmoke,displaySmoke:displaySmoke)
            delegate.restoreOnOpen=recovery
            app.delegate=delegate
            app.run()
        } catch {fputs("Preview failed: \(error)\n",stderr);exit(1)}
    }
}
