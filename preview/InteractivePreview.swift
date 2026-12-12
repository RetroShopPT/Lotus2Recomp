import Cocoa
import Metal
import MetalKit
import GameController

private let w=320, h=200, rgbaBytes=320*200*4
private let shader="""
#include <metal_stdlib>
using namespace metal;
struct VOut { float4 position [[position]]; float2 uv; };
vertex VOut lotus_vertex(uint id [[vertex_id]]) {
    constexpr float2 pos[]={{-1,1},{-1,-1},{1,1},{1,-1}};
    constexpr float2 uv[]={{0,0},{0,1},{1,0},{1,1}};
    return {float4(pos[id],0,1),uv[id]};
}
fragment float4 lotus_fragment(VOut in [[stage_in]],texture2d<float> tex [[texture(0)]]) {
    constexpr sampler nearest(coord::normalized,address::clamp_to_edge,filter::nearest);
    return tex.sample(nearest,in.uv);
}
"""
enum PreviewError: Error { case metal, pipeline, texture, command, mismatch }
final class Presenter {
    let device:MTLDevice, queue:MTLCommandQueue, pipeline:MTLRenderPipelineState, image:MTLTexture
    init() throws {
        guard let d=MTLCreateSystemDefaultDevice(),let q=d.makeCommandQueue() else {throw PreviewError.metal}
        device=d;queue=q
        let lib=try d.makeLibrary(source:shader,options:nil)
        let desc=MTLRenderPipelineDescriptor()
        desc.vertexFunction=lib.makeFunction(name:"lotus_vertex")
        desc.fragmentFunction=lib.makeFunction(name:"lotus_fragment")
        desc.colorAttachments[0].pixelFormat = .bgra8Unorm
        pipeline=try d.makeRenderPipelineState(descriptor:desc)
        let td=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:w,height:h,mipmapped:false)
        td.storageMode = .shared;td.usage = .shaderRead
        guard let t=d.makeTexture(descriptor:td) else {throw PreviewError.texture}
        image=t
        upload(Data(repeating:0,count:rgbaBytes))
    }
    func upload(_ data:Data) {
        guard data.count==rgbaBytes else{return}
        data.withUnsafeBytes { b in
            if let p=b.baseAddress {
                image.replace(region:MTLRegionMake2D(0,0,w,h),mipmapLevel:0,withBytes:p,bytesPerRow:w*4)
            }
        }
    }
    func encode(_ pass:MTLRenderPassDescriptor,width:Int,height:Int,present:MTLDrawable?=nil) throws {
        guard width>0,height>0,let cmd=queue.makeCommandBuffer(),let e=cmd.makeRenderCommandEncoder(descriptor:pass) else {throw PreviewError.command}
        let scale=min(Double(width)/Double(w),Double(height)/Double(h))
        let vw=Double(w)*scale,vh=Double(h)*scale
        e.setViewport(MTLViewport(originX:(Double(width)-vw)/2,originY:(Double(height)-vh)/2,width:vw,height:vh,znear:0,zfar:1))
        e.setRenderPipelineState(pipeline)
        e.setFragmentTexture(image,index:0)
        e.drawPrimitives(type:.triangleStrip,vertexStart:0,vertexCount:4)
        e.endEncoding()
        if let drawable=present {cmd.present(drawable)}
        cmd.commit();cmd.waitUntilCompleted() // serialize texture reuse; no GPU/CPU race
        guard cmd.status == .completed else {throw PreviewError.command}
    }
    func selfTest() throws {
        var input=Data(count:rgbaBytes)
        input.withUnsafeMutableBytes { raw in
            let p=raw.bindMemory(to:UInt8.self)
            for y in 0..<h {for x in 0..<w {
                let i=(y*w+x)*4
                p[i]=x<160 ? 255:0;p[i+1]=y<100 ? 255:0;p[i+2]=UInt8((x+y)&255);p[i+3]=255
            }}
        }
        upload(input)
        let desc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:640,height:480,mipmapped:false)
        desc.storageMode = .shared;desc.usage = .renderTarget
        guard let output=device.makeTexture(descriptor:desc) else {throw PreviewError.texture}
        let pass=MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture=output
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.colorAttachments[0].clearColor=MTLClearColorMake(0,0,0,1)
        try encode(pass,width:640,height:480)
        var bytes=[UInt8](repeating:0,count:640*480*4)
        output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        for y in 0..<480 {for x in 0..<640 {
            let i=(y*640+x)*4
            if y<40||y>=440 {
                guard bytes[i]==0,bytes[i+1]==0,bytes[i+2]==0,bytes[i+3]==255 else {throw PreviewError.mismatch}
            } else {
                let sx=x/2,sy=(y-40)/2,j=(sy*320+sx)*4
                guard bytes[i]==input[j+2],bytes[i+1]==input[j+1],bytes[i+2]==input[j],bytes[i+3]==255 else {throw PreviewError.mismatch}
            }
        }}
        print("PASS: Metal presentation on \(device.name), 307200 BGRA pixels, nearest sampling and letterbox")
    }
}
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
struct FramePacket {
    var status=LotusPreviewStatus()
    var rgba:Data?
    var pcm:[Int16]=[]
    var audioStatus=LotusAudioStatus()
    var epoch:UInt64=0
    var error:String?
}
final class PreviewApp:NSObject,NSApplicationDelegate,NSWindowDelegate,MTKViewDelegate {
    private let worker=DispatchQueue(label:"lotus.preview.engine",qos:.userInitiated)
    private let presenter:Presenter,smoke:Bool,audioSmoke:Bool,initialPath:String?
    private var audio:HostPCMOutput?,audioError:String?
    private var epoch:UInt64=0,lastStepTime:Double=0,smokePaused=false
    private var window:NSWindow!, game:GameView!, statusLabel:NSTextField!, timer:Timer?
    private var busy=false,paused=false,ready=false,closing=false
    private var status=LotusPreviewStatus()
    private var draws=0,renderErrors=0
    init(presenter:Presenter,path:String?,smoke:Bool,audioSmoke:Bool){self.presenter=presenter;initialPath=path;self.smoke=smoke;self.audioSmoke=audioSmoke}
    func applicationDidFinishLaunching(_ notification:Notification) {
        let root=NSView()
        window=NSWindow(contentRect:NSRect(x:0,y:0,width:960,height:680),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
        window.title="Ultimate Lotus 2 — Interactive Preview 0.2"
        window.minSize=NSSize(width:640,height:440);window.center();window.delegate=self
        let header=NSTextField(labelWithString:"ULTIMATE LOTUS 2   /   INTERACTIVE PREVIEW 0.2")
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
        for v in [header,game,statusLabel!,help] as [NSView] {v.translatesAutoresizingMaskIntoConstraints=false;root.addSubview(v)}
        NSLayoutConstraint.activate([
            header.leadingAnchor.constraint(equalTo:root.leadingAnchor,constant:20),header.trailingAnchor.constraint(equalTo:root.trailingAnchor,constant:-20),header.topAnchor.constraint(equalTo:root.topAnchor,constant:16),
            game.leadingAnchor.constraint(equalTo:root.leadingAnchor,constant:16),game.trailingAnchor.constraint(equalTo:root.trailingAnchor,constant:-16),game.topAnchor.constraint(equalTo:header.bottomAnchor,constant:12),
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
        let p2=Controls.combine(game.keyboard,pads.first.map(Controls.controller) ?? 0)
        let p1=pads.count>1 ? Controls.controller(pads[1]):0
        let automated=smoke||audioSmoke
        let accelerated=smoke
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
                }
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
            DispatchQueue.main.async {self?.accept(packet)}
        }
    }
    private func accept(_ packet:FramePacket) {
        busy=false
        guard !closing else{return}
        status=packet.status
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
        statusLabel.stringValue="PAL experimental  •  frame \(status.frame)  •  disco \(status.disk_reads)  •  \(status.valid_image != 0 ? "vídeo":"modo não suportado / transição")  •  comandos \(GCController.controllers().count)  •  \(sound)"
        if audioSmoke && status.frame>=800 && !smokePaused {
            smokePaused=true;togglePause()
            precondition(audio?.budget.pending==0)
            DispatchQueue.main.asyncAfter(deadline:.now()+0.12){[weak self] in self?.togglePause()}
            return
        }
        if audioSmoke && status.frame>=1120 {
            guard let a=audio else{exit(5)}
            let q=a.budget
            print("AUDIO_GUI_SMOKE frame=\(status.frame) presented=\(draws) errors=\(renderErrors) gamePrompt=\(status.game_prompt) pcm=\(packet.audioStatus.frames) nonzero=\(packet.audioStatus.nonzero_frames) coreDrops=\(packet.audioStatus.dropped_frames) scheduled=\(q.scheduled) completed=\(q.completed) peak=\(q.peak) rejected=\(q.rejected) flushed=\(q.flushed) pause=\(smokePaused)")
            fflush(stdout)
            let ok=draws>0 && renderErrors==0 && status.game_prompt != UInt64.max && packet.audioStatus.nonzero_frames>0 && packet.audioStatus.dropped_frames==0 && q.completed>0 && q.rejected==0 && q.peak<=q.limit && smokePaused
            a.shutdown();exit(ok ? 0:6)
        }
        if smoke && status.frame>=1120 {
            print("GUI_SMOKE frame=\(status.frame) valid=\(status.valid_frames) presented=\(draws) errors=\(renderErrors) gamePrompt=\(status.game_prompt)")
            fflush(stdout)
            exit(status.valid_frames>0 && draws>0 && renderErrors==0 && status.game_prompt != UInt64.max ? 0:4)
        }
    }
    func draw(in view:MTKView) {
        guard let pass=view.currentRenderPassDescriptor,let drawable=view.currentDrawable else{return}
        do {try presenter.encode(pass,width:drawable.texture.width,height:drawable.texture.height,present:drawable);draws+=1}
        catch {renderErrors+=1;statusLabel?.stringValue="Erro Metal: \(error)"}
    }
    func mtkView(_ view:MTKView,drawableSizeWillChange size:CGSize) {}
    func windowDidResignKey(_ notification:Notification) {game?.pressed.removeAll()}
    func windowWillClose(_ notification:Notification) {closing=true;timer?.invalidate();audio?.shutdown();NSApp.terminate(nil)}
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool {true}
}
@main struct PreviewMain {
    static func main() {
        let args=CommandLine.arguments
        do {
            if args.contains("--input-test"){Controls.selfTest();exit(0)}
            if args.contains("--audio-test"){try HostPCMOutput.selfTest();exit(0)}
            let presenter=try Presenter()
            if args.contains("--metal-test"){try presenter.selfTest();exit(0)}
            let smoke=args.contains("--smoke-test")
            let audioSmoke=args.contains("--audio-smoke-test")
            let path=args.dropFirst().first{!$0.hasPrefix("--")}
            let app=NSApplication.shared;app.setActivationPolicy(.regular)
            let delegate=PreviewApp(presenter:presenter,path:path,smoke:smoke,audioSmoke:audioSmoke)
            app.delegate=delegate
            app.run()
        } catch {fputs("Preview failed: \(error)\n",stderr);exit(1)}
    }
}
