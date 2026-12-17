import Foundation
import AVFoundation

// Reusable host-side 48 kHz stereo transport. All public methods and queue
// accounting run on the main queue. AVAudio callbacks only enqueue completion.
struct PCMQueueBudget {
    // A replacement graph can start at the same epoch and serial.
    // Keep an independent identity alive for every outstanding receipt.
    fileprivate final class Owner {}
    private let owner = Owner()
    struct Ticket {
        fileprivate let owner: Owner
        let epoch: UInt64, serial: UInt64, frames: Int
    }
    let limit:Int
    private(set) var pending=0, peak=0
    private(set) var scheduled:UInt64=0, completed:UInt64=0, rejected:UInt64=0, flushed:UInt64=0
    private(set) var epoch:UInt64=0
    private var serial:UInt64=0
    private var inFlight:[UInt64:Int]=[:]
    init(limit:Int=5760) { precondition(limit>0);self.limit=limit }
    mutating func reserve(_ count:Int)->Ticket? {
        guard count>0 else{return nil}
        guard count<=limit-pending else {rejected+=UInt64(count);return nil}
        pending+=count;peak=max(peak,pending);scheduled+=UInt64(count)
        serial &+= 1
        inFlight[serial]=count
        return Ticket(owner:owner,epoch:epoch,serial:serial,frames:count)
    }
    @discardableResult mutating func complete(_ ticket:Ticket)->Bool {
        guard ticket.owner === owner,ticket.epoch==epoch,inFlight[ticket.serial]==ticket.frames else{return false}
        precondition(ticket.frames<=pending)
        inFlight.removeValue(forKey:ticket.serial)
        pending-=ticket.frames;completed+=UInt64(ticket.frames)
        return true
    }
    mutating func reset() {flushed+=UInt64(pending);pending=0;epoch &+= 1;inFlight.removeAll(keepingCapacity:true)}
}
enum PCMOutputError:Error {case format, allocation, render, mismatch}
final class HostPCMOutput {
    static let sampleRate:Double=48000
    static let prefill=1920, target=2880
    private let fixedPrefillFrames:Int,fixedTargetFrames:Int
    var prefillFrames:Int {
        #if PAULA_HD_RC2
        return adaptiveBuffer.prefillFrames
        #else
        return fixedPrefillFrames
        #endif
    }
    var targetFrames:Int {
        #if PAULA_HD_RC2
        return adaptiveBuffer.targetFrames
        #else
        return fixedTargetFrames
        #endif
    }

    private let engine=AVAudioEngine(),player=AVAudioPlayerNode()
    private let format:AVAudioFormat
    #if PAULA_HD_RC2
    private var adaptiveBuffer=PaulaAdaptiveBuffer()
    func bufferReading()->PaulaBufferReading{adaptiveBuffer.reading}
    private var spatialGraph:PaulaLiveSpatialGraph?
    var spatialPeaks: SIMD4<Float>? { spatialGraph?.peaks }
    private var studioEQ:AVAudioUnitEQ?
    private var explicitOutputID:UInt32?
    private(set) var appliedEQ:[Float]?
    func routeReading()->PaulaRouteReading{
        PaulaAudioRoutes.observe(engine,pending:budget.pending,limit:budget.limit)
    }
    private var routeObserver:NSObjectProtocol?
    private var routeInvalidated=false
    // Opt-in diagnostic in memory only. Do not retain route names or IDs.
    private var routeDiagnostics=AudioRouteDiagnostics()
    func routeDiagnosticReport()->String { routeDiagnostics.compactReport() }
    private func noteRouteConfigurationChanged(){
        dispatchPrecondition(condition:.onQueue(.main))
        routeInvalidated=true
        routeDiagnostics.record(.configurationChanged,pending:budget.pending,
                                running:engine.isRunning,paused:paused)
    }
    #endif
    var rendererName:String {
        #if PAULA_HD_RC2
        if let g=spatialGraph{return g.rendererName}
        if studioEQ != nil{return "Digital HD / EQ"}
        #endif
        return "Original stereo"
    }
    var spatialActive:Bool {
        #if PAULA_HD_RC2
        return spatialGraph != nil
        #else
        return false
        #endif
    }
    var digitalActive:Bool {
        #if PAULA_HD_RC2
        return studioEQ != nil
        #else
        return false
        #endif
    }
    private(set) var budget=PCMQueueBudget()
    private(set) var paused=false,started=false
    var graphStopped:Bool { paused && !started && !engine.isRunning && budget.pending==0 }
    var running:Bool {
        #if PAULA_HD_RC2
        if (spatialActive || digitalActive || explicitOutputID != nil) && routeInvalidated{return false}
        #endif
        return engine.isRunning
    }
    func setVolume(_ value:Double, muted:Bool) {
        dispatchPrecondition(condition:.onQueue(.main))
        let gain:Float=muted ? 0:Float(value.isFinite ? max(0,min(1,value)):0.35)
        #if PAULA_HD_RC2
        if spatialActive {engine.mainMixerNode.outputVolume=gain;return}
        #endif
        player.volume=gain
    }
    init(muted:Bool=false,ntsc:Bool=false,spatial:Bool=false,eqGains:[Float]?=nil,outputID:UInt32?=nil,bufferProfile:String="classic") throws {
        // NTSC submits shorter (~800 sample) buffers. Keep additional
        // host-side scheduling headroom without changing emulated audio.
        fixedPrefillFrames=ntsc ? 2880:Self.prefill
        fixedTargetFrames=ntsc ? 3840:Self.target
        #if PAULA_HD_RC2
        guard let profile=PaulaBufferProfile(rawValue:bufferProfile) else{throw PCMOutputError.format}
        adaptiveBuffer=PaulaAdaptiveBuffer(profile:profile,ntsc:ntsc)
        #else
        guard bufferProfile=="classic" else{throw PCMOutputError.format}
        #endif
        guard let f=AVAudioFormat(standardFormatWithSampleRate:Self.sampleRate,channels:2) else {throw PCMOutputError.format}
        format=f
        #if PAULA_HD_RC2
        guard !(spatial && eqGains != nil) else{throw PCMOutputError.format}
        explicitOutputID=outputID
        if let id=outputID{try PaulaAudioRoutes.select(id,on:engine)}
        if spatial {
            spatialGraph=try PaulaLiveSpatialGraph(engine:engine)
            engine.mainMixerNode.outputVolume=muted ? 0:0.35
        } else {
            engine.attach(player)
            if let gains=eqGains {
                guard gains.count==3 else{throw PCMOutputError.format}
                let unit=AVAudioUnitEQ(numberOfBands:3)
                try PaulaStudioEQ(bass:gains[0],middle:gains[1],treble:gains[2]).apply(to:unit)
                engine.attach(unit);engine.connect(player,to:unit,format:f)
                engine.connect(unit,to:engine.mainMixerNode,format:f);studioEQ=unit;appliedEQ=gains
            } else {engine.connect(player,to:engine.mainMixerNode,format:f)}
            player.volume=muted ? 0:0.35
        }
        #else
        guard !spatial,eqGains==nil,outputID==nil else{throw PCMOutputError.format}
        engine.attach(player);engine.connect(player,to:engine.mainMixerNode,format:f)
        player.volume=muted ? 0:0.35
        #endif
        engine.prepare()
        try engine.start()
        #if PAULA_HD_RC2
        if let id=explicitOutputID,PaulaAudioRoutes.currentID(engine) != id {
            engine.stop();throw PaulaRouteError.readback
        }
        if spatialActive || digitalActive || explicitOutputID != nil {
            routeDiagnostics.record(.graphStarted,pending:budget.pending,
                                    running:engine.isRunning,paused:paused)
            routeObserver=NotificationCenter.default.addObserver(forName:.AVAudioEngineConfigurationChange,object:engine,queue:.main){[weak self] _ in
                self?.noteRouteConfigurationChanged()
            }
        }
        #endif
    }
    static func buffer(_ input:[Int16],format:AVAudioFormat) throws -> AVAudioPCMBuffer {
        guard !input.isEmpty,input.count%2==0,format.channelCount==2,
              format.commonFormat == .pcmFormatFloat32,!format.isInterleaved,
              input.count/2<=Int(UInt32.max) else {throw PCMOutputError.format}
        let n=input.count/2
        guard let b=AVAudioPCMBuffer(pcmFormat:format,frameCapacity:AVAudioFrameCount(n)),
              let ch=b.floatChannelData else {throw PCMOutputError.allocation}
        b.frameLength=AVAudioFrameCount(n)
        for i in 0..<n {
            ch[0][i]=Float(input[i*2])/32768
            ch[1][i]=Float(input[i*2+1])/32768
        }
        return b
    }
    private func completeTicket(_ ticket:PCMQueueBudget.Ticket){
        dispatchPrecondition(condition:.onQueue(.main))
        guard budget.complete(ticket) else{return}
        #if PAULA_HD_RC2
        if started && !paused{
            adaptiveBuffer.completed(frames:ticket.frames,pending:budget.pending)
        }
        #endif
    }
    func enqueue(_ input:[Int16],raw4:[Float]=[]) throws {
        dispatchPrecondition(condition:.onQueue(.main))
        guard !paused,!input.isEmpty else{return}
        #if PAULA_HD_RC2
        if let g=spatialGraph {
            guard running,input.count%2==0,raw4.count==input.count*2 else{throw PCMOutputError.mismatch}
            let buffers=try g.buffers(raw4)
            guard let ticket=budget.reserve(input.count/2) else{throw PCMOutputError.render}
            try g.schedule(buffers){[weak self] in self?.completeTicket(ticket)}
            if !started && budget.pending>=prefillFrames {g.playAligned();started=true}
            return
        }
        #endif
        let b=try Self.buffer(input,format:format)
        guard let ticket=budget.reserve(Int(b.frameLength)) else{return}
        player.scheduleBuffer(b,at:nil,options:[],completionCallbackType:.dataPlayedBack){[weak self] _ in
            DispatchQueue.main.async {self?.completeTicket(ticket)}
        }
        if !started && budget.pending>=prefillFrames {player.play();started=true}
    }
    func suspend() {
        dispatchPrecondition(condition:.onQueue(.main))
        // Invalidate completion tickets before stopping, so callbacks for
        // flushed buffers cannot subtract from a later playback generation.
        paused=true;budget.reset()
        #if PAULA_HD_RC2
        adaptiveBuffer.pauseBoundary()
        if let g=spatialGraph {g.stop()} else {player.stop()}
        #else
        player.stop()
        #endif
        started=false
    }
    func resume() {
        dispatchPrecondition(condition:.onQueue(.main))
        paused=false
    }
    func shutdown() {
        suspend()
        #if PAULA_HD_RC2
        if let token=routeObserver {NotificationCenter.default.removeObserver(token);routeObserver=nil}
        routeDiagnostics.record(.graphShutdown,pending:budget.pending,
                                running:engine.isRunning,paused:paused)
        #endif
        engine.stop()
    }
    static func selfTest() throws {
        var q=PCMQueueBudget(limit:2880)
        let a=q.reserve(960)!,b=q.reserve(960)!,c=q.reserve(960)!
        var replacement = PCMQueueBudget(limit:2880)
        let sameNumbers = replacement.reserve(960)!
        precondition(!replacement.complete(a) && !q.complete(sameNumbers))
        precondition(replacement.complete(sameNumbers) && replacement.completed == 960)
        precondition(q.pending==2880&&q.reserve(1)==nil&&q.rejected==1)
        precondition(q.complete(a));precondition(q.pending==1920&&q.completed==960)
        precondition(!q.complete(a)&&q.pending==1920&&q.completed==960)
        q.reset();precondition(q.pending==0&&q.flushed==1920)
        let d=q.reserve(960)!
        precondition(!q.complete(b) && !q.complete(c));precondition(q.pending==960)
        precondition(q.complete(d));precondition(q.pending==0&&q.completed==1920&&q.peak==2880)
        precondition(!q.complete(d)&&q.completed==1920)
        print("PASS: bounded PCM queue, backpressure, flush and stale callback epochs")
        // Real AVAudioEngine graph, offline rendering, synthetic stereo only.
        let e=AVAudioEngine(),p=AVAudioPlayerNode()
        guard let f=AVAudioFormat(standardFormatWithSampleRate:sampleRate,channels:2) else {throw PCMOutputError.format}
        e.attach(p);e.connect(p,to:e.mainMixerNode,format:f)
        try e.enableManualRenderingMode(.offline,format:f,maximumFrameCount:512)
        var input=[Int16]()
        for i in 0..<4096 {
            let sign:Int16=i%128<64 ? 1:-1
            input.append(sign*8192);input.append(-sign*4096)
        }
        let source=try buffer(input,format:f)
        guard let channels=source.floatChannelData,
              channels[0][0]==0.25,channels[1][0] == -0.125,
              channels[0][64] == -0.25,channels[1][64]==0.125 else {throw PCMOutputError.mismatch}
        p.scheduleBuffer(source,completionHandler:nil)
        try e.start();p.play()
        defer {p.stop();e.stop();e.disableManualRenderingMode()}
        guard let output=AVAudioPCMBuffer(pcmFormat:f,frameCapacity:512) else {throw PCMOutputError.allocation}
        var frames=0,nonzero=0,maxError:Float=0
        var energyL:Double=0,energyR:Double=0
        while frames<4096 {
            let status=try e.renderOffline(512,to:output)
            guard status == .success,output.frameLength==512,let ch=output.floatChannelData else {throw PCMOutputError.render}
            for i in 0..<Int(output.frameLength) {
                let l=ch[0][i],r=ch[1][i]
                if abs(l)>0.001||abs(r)>0.001 {nonzero+=1}
                energyL+=Double(l*l);energyR+=Double(r*r)
                maxError=max(maxError,abs(l+2*r))
            }
            frames+=Int(output.frameLength)
        }
        guard nonzero>3000,energyL>100,energyR>20,maxError<0.0001 else {throw PCMOutputError.mismatch}
        print("PASS: AVAudioEngine offline \(frames) stereo frames, \(nonzero) nonzero, channel ratio preserved, max error \(maxError)")
    }
}
