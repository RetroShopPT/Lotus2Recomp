import Foundation
import AVFoundation

// Reusable host-side 48 kHz stereo transport. All public methods and queue
// accounting run on the main queue. AVAudio callbacks only enqueue completion.
struct PCMQueueBudget {
    struct Ticket { let epoch:UInt64, frames:Int }
    let limit:Int
    private(set) var pending=0, peak=0
    private(set) var scheduled:UInt64=0, completed:UInt64=0, rejected:UInt64=0, flushed:UInt64=0
    private(set) var epoch:UInt64=0
    init(limit:Int=5760) { precondition(limit>0);self.limit=limit }
    mutating func reserve(_ count:Int)->Ticket? {
        guard count>0 else{return nil}
        guard count<=limit-pending else {rejected+=UInt64(count);return nil}
        pending+=count;peak=max(peak,pending);scheduled+=UInt64(count)
        return Ticket(epoch:epoch,frames:count)
    }
    mutating func complete(_ ticket:Ticket) {
        guard ticket.epoch==epoch else{return}
        precondition(ticket.frames<=pending)
        pending-=ticket.frames;completed+=UInt64(ticket.frames)
    }
    mutating func reset() {flushed+=UInt64(pending);pending=0;epoch &+= 1}
}
enum PCMOutputError:Error {case format, allocation, render, mismatch}
final class HostPCMOutput {
    static let sampleRate:Double=48000
    static let prefill=1920, target=2880
    let prefillFrames:Int,targetFrames:Int

    private let engine=AVAudioEngine(),player=AVAudioPlayerNode()
    private let format:AVAudioFormat
    private(set) var budget=PCMQueueBudget()
    private(set) var paused=false,started=false
    var running:Bool {engine.isRunning}
    func setVolume(_ value:Double, muted:Bool) {
        dispatchPrecondition(condition:.onQueue(.main))
        player.volume=muted ? 0:Float(value.isFinite ? max(0,min(1,value)):0.35)
    }
    init(muted:Bool=false,ntsc:Bool=false) throws {
        // NTSC submits shorter (~800 sample) buffers. Keep additional
        // host-side scheduling headroom without changing emulated audio.
        prefillFrames=ntsc ? 2880:Self.prefill
        targetFrames=ntsc ? 3840:Self.target
        guard let f=AVAudioFormat(standardFormatWithSampleRate:Self.sampleRate,channels:2) else {throw PCMOutputError.format}
        format=f
        engine.attach(player)
        engine.connect(player,to:engine.mainMixerNode,format:f)
        // Conservative initial gain, not an automatic change to system volume.
        player.volume=muted ? 0:0.35
        engine.prepare()
        try engine.start()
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
    func enqueue(_ input:[Int16]) throws {
        dispatchPrecondition(condition:.onQueue(.main))
        guard !paused,!input.isEmpty else{return}
        let b=try Self.buffer(input,format:format)
        guard let ticket=budget.reserve(Int(b.frameLength)) else{return}
        player.scheduleBuffer(b,at:nil,options:[],completionCallbackType:.dataPlayedBack){[weak self] _ in
            DispatchQueue.main.async {self?.budget.complete(ticket)}
        }
        if !started && budget.pending>=prefillFrames {player.play();started=true}
    }
    func suspend() {
        dispatchPrecondition(condition:.onQueue(.main))
        // Invalidate completion tickets before stopping, so callbacks for
        // flushed buffers cannot subtract from a later playback generation.
        paused=true;budget.reset();player.stop();started=false
    }
    func resume() {
        dispatchPrecondition(condition:.onQueue(.main))
        paused=false
    }
    func shutdown() {
        suspend();engine.stop()
    }
    static func selfTest() throws {
        var q=PCMQueueBudget(limit:2880)
        let a=q.reserve(960)!,b=q.reserve(960)!,c=q.reserve(960)!
        precondition(q.pending==2880&&q.reserve(1)==nil&&q.rejected==1)
        q.complete(a);precondition(q.pending==1920&&q.completed==960)
        q.reset();precondition(q.pending==0&&q.flushed==1920)
        let d=q.reserve(960)!
        q.complete(b);q.complete(c);precondition(q.pending==960)
        q.complete(d);precondition(q.pending==0&&q.completed==1920&&q.peak==2880)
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
