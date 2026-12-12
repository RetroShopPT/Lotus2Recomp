import Cocoa
import Metal
import MetalKit
import GameController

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
    var keyboard:UInt32 {pressed.reduce(0){$0|Controls.key($1)}}
    override var acceptsFirstResponder:Bool {true}
    override func keyDown(with event:NSEvent) {
        if event.keyCode==53 {if !event.isARepeat {pauseAction?()};return}
        if Controls.key(event.keyCode) != 0 {pressed.insert(event.keyCode)} else {super.keyDown(with:event)}
    }
    override func keyUp(with event:NSEvent) {
        if Controls.key(event.keyCode) != 0 {pressed.remove(event.keyCode)} else {super.keyUp(with:event)}
    }
}
private enum PreviewBuild {
    #if LOTUS_HYBRID_PREVIEW
    static let version="0.10 Hybrid"
    static let cpu="ARM64 híbrido"
    #else
    static let version="0.3"
    static let cpu="Musashi"
    #endif
}
struct FramePacket {
    var status=LotusPreviewStatus()
    var rgba:Data?
    var pcm:[Int16]=[]
    var audioStatus=LotusAudioStatus()
    var epoch:UInt64=0
    var inputFlags:UInt32=0
    var nativeCount:UInt64=0
    var fetchedCount:UInt64=0
    var error:String?
}
final class PreviewApp:NSObject,NSApplicationDelegate,NSWindowDelegate,MTKViewDelegate {
    private let worker=DispatchQueue(label:"lotus.preview.engine",qos:.userInitiated)
    private let presenter:Presenter,smoke:Bool,audioSmoke:Bool,raceSmoke:Bool,initialPath:String?
    private var classicMode=false,hidAvailable=false,swapPorts=false,fireUsage:UInt32=0
    private var raceInputs:UInt32=0
    private var audio:HostPCMOutput?,audioError:String?
    private var epoch:UInt64=0,lastStepTime:Double=0,smokePaused=false
    private var window:NSWindow!, game:GameView!, statusLabel:NSTextField!, timer:Timer?
    private var busy=false,paused=false,ready=false,closing=false
    private var status=LotusPreviewStatus()
    private var draws=0,renderErrors=0
    init(presenter:Presenter,path:String?,smoke:Bool,audioSmoke:Bool,raceSmoke:Bool){self.presenter=presenter;initialPath=path;self.smoke=smoke;self.audioSmoke=audioSmoke;self.raceSmoke=raceSmoke}
    func applicationDidFinishLaunching(_ notification:Notification) {
        let root=NSView()
        window=NSWindow(contentRect:NSRect(x:0,y:0,width:960,height:680),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
        window.title="Ultimate Lotus 2 — Interactive Preview \(PreviewBuild.version)"
        window.minSize=NSSize(width:840,height:440);window.center();window.delegate=self
        let header=NSTextField(labelWithString:"ULTIMATE LOTUS 2   /   INTERACTIVE PREVIEW \(PreviewBuild.version.uppercased())")
        header.font=NSFont.monospacedSystemFont(ofSize:14,weight:.semibold)
        statusLabel=NSTextField(labelWithString:"A carregar o motor de investigação…")
        statusLabel.font=NSFont.monospacedSystemFont(ofSize:11,weight:.regular)
        statusLabel.lineBreakMode = .byTruncatingTail
        let help=NSTextField(labelWithString:"Setas / WASD • Espaço / Enter = Fire • Esc = Pausa • Gamepad: D-pad / stick + A")
        help.font=NSFont.systemFont(ofSize:12);help.textColor = .secondaryLabelColor
        game=GameView(frame:.zero,device:presenter.device)
        game.colorPixelFormat = .bgra8Unorm;game.clearColor=MTLClearColorMake(0,0,0,1)
        game.isPaused=true;game.enableSetNeedsDisplay=true;game.delegate=self
        game.pauseAction={[weak self] in self?.togglePause()}
        let modes=NSPopUpButton(frame:.zero,pullsDown:false)
        modes.addItems(withTitles:CRTMode.allCases.map{$0.name})
        modes.selectItem(at:presenter.mode.rawValue);modes.target=self;modes.action=#selector(crtChanged(_:))
        let intensity=NSSlider(value:Double(presenter.intensity),minValue:0,maxValue:1,target:self,action:#selector(intensityChanged(_:)))
        intensity.controlSize = .small;intensity.widthAnchor.constraint(equalToConstant:94).isActive=true
        intensity.toolTip="Intensidade das scanlines, máscara e brilho CRT"
        let aspect=NSButton(checkboxWithTitle:"4:3",target:self,action:#selector(aspectChanged(_:)))
        let backend=NSPopUpButton(frame:.zero,pullsDown:false)
        backend.addItems(withTitles:["GameController","USB HID clássico"]);backend.target=self;backend.action=#selector(backendChanged(_:))
        let swap=NSButton(checkboxWithTitle:"Trocar portas",target:self,action:#selector(swapChanged(_:)))
        let fire=NSPopUpButton(frame:.zero,pullsDown:false)
        fire.addItems(withTitles:["Fire: qualquer","Fire: 1","Fire: 2","Fire: 3","Fire: 4"]);fire.target=self;fire.action=#selector(fireChanged(_:))
        let toolbar=NSStackView(views:[modes,intensity,aspect,backend,swap,fire])
        toolbar.orientation = .horizontal;toolbar.alignment = .centerY;toolbar.spacing=8
        toolbar.distribution = .fill
        for v in [header,toolbar,game,statusLabel!,help] as [NSView] {v.translatesAutoresizingMaskIntoConstraints=false;root.addSubview(v)}
        NSLayoutConstraint.activate([
            header.leadingAnchor.constraint(equalTo:root.leadingAnchor,constant:20),header.trailingAnchor.constraint(equalTo:root.trailingAnchor,constant:-20),header.topAnchor.constraint(equalTo:root.topAnchor,constant:16),
            toolbar.leadingAnchor.constraint(equalTo:header.leadingAnchor),toolbar.trailingAnchor.constraint(lessThanOrEqualTo:header.trailingAnchor),toolbar.topAnchor.constraint(equalTo:header.bottomAnchor,constant:10),
            game.leadingAnchor.constraint(equalTo:root.leadingAnchor,constant:16),game.trailingAnchor.constraint(equalTo:root.trailingAnchor,constant:-16),game.topAnchor.constraint(equalTo:toolbar.bottomAnchor,constant:10),
            statusLabel.leadingAnchor.constraint(equalTo:header.leadingAnchor),statusLabel.trailingAnchor.constraint(equalTo:header.trailingAnchor),statusLabel.topAnchor.constraint(equalTo:game.bottomAnchor,constant:12),
            help.leadingAnchor.constraint(equalTo:header.leadingAnchor),help.trailingAnchor.constraint(equalTo:header.trailingAnchor),help.topAnchor.constraint(equalTo:statusLabel.bottomAnchor,constant:8),help.bottomAnchor.constraint(equalTo:root.bottomAnchor,constant:-14)
        ])
        window.contentView=root;window.makeKeyAndOrderFront(nil);window.makeFirstResponder(game)
        NSApp.activate(ignoringOtherApps:true)
        if let p=initialPath {open(p)}
        else {
            let panel=NSOpenPanel();panel.canChooseDirectories=false;panel.allowsMultipleSelection=false
            panel.message="Seleciona o ADF Amiga de referência. Os dados não são incluídos na aplicação."
            panel.beginSheetModal(for:window){[weak self] result in
                if result == .OK,let url=panel.url {self?.open(url.path)}
                else {NSApp.terminate(nil)}
            }
        }
    }
    @objc private func crtChanged(_ sender:NSPopUpButton) {
        presenter.mode=CRTMode(rawValue:sender.indexOfSelectedItem) ?? .pixel;game.draw();window.makeFirstResponder(game)
    }
    @objc private func intensityChanged(_ sender:NSSlider) {
        presenter.intensity=sender.floatValue;game.draw()
    }
    @objc private func aspectChanged(_ sender:NSButton) {
        presenter.aspect43=sender.state == .on;game.draw();window.makeFirstResponder(game)
    }
    @objc private func backendChanged(_ sender:NSPopUpButton) {
        game.pressed.removeAll();classicMode=sender.indexOfSelectedItem==1
        if classicMode {
            hidAvailable=classic_hid_open() != 0
            if !hidAvailable {statusLabel.stringValue="USB HID indisponível — verificar permissões e adaptador"}
        } else {classic_hid_close();hidAvailable=false}
        window.makeFirstResponder(game)
    }
    @objc private func swapChanged(_ sender:NSButton) {
        swapPorts=sender.state == .on;game.pressed.removeAll();window.makeFirstResponder(game)
    }
    @objc private func fireChanged(_ sender:NSPopUpButton) {
        fireUsage=UInt32(max(0,sender.indexOfSelectedItem));window.makeFirstResponder(game)
    }
    private func open(_ path:String) {
        worker.async { [weak self] in
            let code=path.withCString{lotus_preview_open($0)}
            let pcmEnabled=code==0 ? lotus_preview_audio_enable() != 0:false
            DispatchQueue.main.async {
                guard let self=self,!self.closing else{return}
                if code != 0 {
                    self.statusLabel.stringValue=code==2 ? "ADF não suportado: hash diferente da versão CPY de referência." : "Não foi possível abrir o ADF (erro \(code))."
                    if self.smoke || self.audioSmoke {exit(2)}
                    return
                }
                if !self.smoke {
                    do {
                        guard pcmEnabled else {throw PCMOutputError.format}
                        self.audio=try HostPCMOutput(muted:self.audioSmoke)
                    } catch {self.audioError=String(describing:error);if self.audioSmoke {print("AUDIO_INIT_FAIL \(error)");exit(5)}}
                }
                self.ready=true
                self.timer=Timer.scheduledTimer(withTimeInterval:0.005,repeats:true){[weak self] _ in self?.tick()}
            }
        }
    }
    private func togglePause() {
        paused.toggle();epoch &+= 1;game.pressed.removeAll()
        if paused {audio?.suspend();statusLabel.stringValue="PAUSA — Esc para continuar"}
        else {audio?.resume();lastStepTime=0}
    }
    private func tick() {
        guard ready,!closing,!paused,!busy else{return}
        if let a=audio,!a.running {
            a.shutdown();audio=nil;audioError="Dispositivo de áudio interrompido"
            if audioSmoke {exit(5)}
        }
        if let a=audio {
            guard a.budget.pending<HostPCMOutput.target else{return}
        } else if !smoke {
            let now=ProcessInfo.processInfo.systemUptime
            guard now-lastStepTime>=0.0195 else{return}
            lastStepTime=now
        }
        busy=true
        let packetEpoch=epoch
        let pads=GCController.controllers()
        var primary:UInt32=0,secondary:UInt32=0
        if window.isKeyWindow {
            if classicMode {
                if hidAvailable {
                    classic_hid_fire_button(0,fireUsage);classic_hid_fire_button(1,fireUsage)
                    primary=classic_hid_read(0);secondary=classic_hid_read(1)
                }
            } else {
                primary=pads.first.map(Controls.controller) ?? 0
                secondary=pads.count>1 ? Controls.controller(pads[1]):0
            }
        }
        let player1=Controls.combine(window.isKeyWindow ? game.keyboard:0,primary)
        let p1=swapPorts ? player1:secondary
        let p2=swapPorts ? secondary:player1
        let automated=smoke||audioSmoke
        let accelerated=smoke
        let racing=raceSmoke
        worker.async { [weak self] in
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
                        if f>=2260 && f<2720 {in2|=16}
                        if f>=2370 && f<2400 {in2|=1}
                        if f>=2490 && f<2520 {in2|=2}
                        if f>=2720 && f<2820 {in2|=8}
                        if f>=2920 && f<3020 {in2|=4}
                    }
                }
                packet.inputFlags |= in2
                let rc=lotus_preview_step(automated ? 0:p1,in2,1)
                lotus_preview_status(&packet.status)
                if rc<0 {packet.error=String(cString:lotus_preview_fault());break}
            }
            var data=Data(count:rgbaBytes)
            let copied=data.withUnsafeMutableBytes{lotus_preview_copy_rgba($0.bindMemory(to:UInt8.self).baseAddress,rgbaBytes)}
            if copied != 0 {packet.rgba=data}
            var temp=[Int16](repeating:0,count:4096*2)
            while true {
                let n=temp.withUnsafeMutableBufferPointer{lotus_preview_audio_drain($0.baseAddress,4096)}
                if n==0 {break}
                // The accelerated smoke test discards PCM and never starts the device.
                if !accelerated {packet.pcm.append(contentsOf:temp.prefix(n*2))}
            }
            lotus_preview_audio_status(&packet.audioStatus)
            #if LOTUS_HYBRID_PREVIEW
            packet.nativeCount=lotus_native_executions()
            packet.fetchedCount=lotus_native_fetched()
            #endif
            DispatchQueue.main.async {self?.accept(packet)}
        }
    }
    private func accept(_ packet:FramePacket) {
        busy=false
        guard !closing else{return}
        status=packet.status
        raceInputs |= packet.inputFlags
        if let err=packet.error {
            paused=true;audio?.suspend();statusLabel.stringValue="Motor interrompido: \(err)"
            if smoke || audioSmoke {print("GUI fault: \(err)");exit(3)}
            return
        }
        if let rgba=packet.rgba {presenter.upload(rgba);game.draw()}
        if paused || packet.epoch != epoch {return}
        if let a=audio {
            do {try a.enqueue(packet.pcm)}
            catch {a.shutdown();audio=nil;audioError=String(describing:error);if audioSmoke {exit(5)}}
        }
        let sound=audio.map{"Paula 48 kHz • fila \($0.budget.pending)"} ?? (audioError==nil ? "sem áudio":"áudio indisponível")
        let controllerStatus=classicMode ? (hidAvailable ? "HID \(classic_hid_count())" : "HID indisponível") : "GC \(GCController.controllers().count)"
        #if LOTUS_HYBRID_PREVIEW
        let ratio=packet.fetchedCount>0 ? Double(packet.nativeCount)*100/Double(packet.fetchedCount):0
        let cpuStatus=String(format:"ARM64 %.1f%%",ratio)
        let cpuDiagnostic=" native=\(packet.nativeCount) fetched=\(packet.fetchedCount)"
        let nativeOK=packet.nativeCount>0 && packet.nativeCount<=packet.fetchedCount
        #else
        let cpuStatus="Musashi"
        let cpuDiagnostic=""
        let nativeOK=true
        #endif
        statusLabel.stringValue="\(cpuStatus)  •  PAL experimental  •  frame \(status.frame)  •  disco \(status.disk_reads)  •  \(status.valid_image != 0 ? "vídeo":"modo não suportado / transição")  •  \(controllerStatus)  •  \(sound)"
        if audioSmoke && status.frame>=800 && !smokePaused {
            smokePaused=true;togglePause()
            precondition(audio?.budget.pending==0)
            DispatchQueue.main.asyncAfter(deadline:.now()+0.12){[weak self] in self?.togglePause()}
            return
        }
        if audioSmoke && status.frame>=1120 {
            guard let a=audio else{exit(5)}
            let q=a.budget
            print("AUDIO_GUI_SMOKE frame=\(status.frame) presented=\(draws) errors=\(renderErrors) gamePrompt=\(status.game_prompt) pcm=\(packet.audioStatus.frames) nonzero=\(packet.audioStatus.nonzero_frames) coreDrops=\(packet.audioStatus.dropped_frames) scheduled=\(q.scheduled) completed=\(q.completed) peak=\(q.peak) rejected=\(q.rejected) flushed=\(q.flushed) pause=\(smokePaused)\(cpuDiagnostic)")
            fflush(stdout)
            let ok=draws>0 && renderErrors==0 && status.game_prompt != UInt64.max && packet.audioStatus.nonzero_frames>0 && packet.audioStatus.dropped_frames==0 && q.completed>0 && q.rejected==0 && q.peak<=q.limit && smokePaused && nativeOK
            a.shutdown();exit(ok ? 0:6)
        }
        if raceSmoke && status.frame>=3122 {
            print("RACE_GUI_SMOKE frame=\(status.frame) valid=\(status.valid_frames) presented=\(draws) errors=\(renderErrors) gamePrompt=\(status.game_prompt) inputs=\(raceInputs) pcm=\(packet.audioStatus.frames) nonzero=\(packet.audioStatus.nonzero_frames) drops=\(packet.audioStatus.dropped_frames)\(cpuDiagnostic)")
            fflush(stdout)
            exit(status.valid_frames>1500 && draws>100 && renderErrors==0 && raceInputs==31 && packet.audioStatus.nonzero_frames>0 && packet.audioStatus.dropped_frames==0 && nativeOK ? 0:7)
        }
        if smoke && !raceSmoke && status.frame>=1120 {
            print("GUI_SMOKE frame=\(status.frame) valid=\(status.valid_frames) presented=\(draws) errors=\(renderErrors) gamePrompt=\(status.game_prompt)\(cpuDiagnostic)")
            fflush(stdout)
            exit(status.valid_frames>0 && draws>0 && renderErrors==0 && status.game_prompt != UInt64.max && nativeOK ? 0:4)
        }
    }
    func draw(in view:MTKView) {
        guard let pass=view.currentRenderPassDescriptor,let drawable=view.currentDrawable else{return}
        do {try presenter.encode(pass,width:drawable.texture.width,height:drawable.texture.height,present:drawable);draws+=1}
        catch {renderErrors+=1;statusLabel?.stringValue="Erro Metal: \(error)"}
    }
    func mtkView(_ view:MTKView,drawableSizeWillChange size:CGSize) {}
    func windowDidResignKey(_ notification:Notification) {game?.pressed.removeAll()}
    func windowWillClose(_ notification:Notification) {closing=true;timer?.invalidate();audio?.shutdown();classic_hid_close();NSApp.terminate(nil)}
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool {true}
}
@main struct PreviewMain {
    static func main() {
        let args=CommandLine.arguments
        do {
            if args.contains("--input-test"){Controls.selfTest();exit(0)}
            if args.contains("--audio-test"){try HostPCMOutput.selfTest();exit(0)}
            if args.contains("--hid-test"){exit(classic_hid_self_test() != 0 ? 0:1)}
            let presenter=try Presenter()
            if args.contains("--metal-test"){try presenter.selfTest();exit(0)}
            let raceSmoke=args.contains("--race-smoke-test")
            let smoke=args.contains("--smoke-test")||raceSmoke
            let audioSmoke=args.contains("--audio-smoke-test")
            if raceSmoke {presenter.mode = .arcade;presenter.intensity=0.85}
            let path=args.dropFirst().first{!$0.hasPrefix("--")}
            let app=NSApplication.shared;app.setActivationPolicy(.regular)
            let delegate=PreviewApp(presenter:presenter,path:path,smoke:smoke,audioSmoke:audioSmoke,raceSmoke:raceSmoke)
            app.delegate=delegate
            app.run()
        } catch {fputs("Preview failed: \(error)\n",stderr);exit(1)}
    }
}
