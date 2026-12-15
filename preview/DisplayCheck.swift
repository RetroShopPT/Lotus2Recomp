import Cocoa
import Metal
import QuartzCore

// Results describe this calibration strip only. The rate request, callbacks
// and actual drawable presentation times are deliberately separate.
struct StudioSample {
    private(set) var callbacks = [Double]()
    private(set) var presented = [Double]()
    private(set) var submitted = 0
    private(set) var rejected = 0
    private(set) var stale = 0
    let generation: UInt64

    mutating func record(_ stamp: Double) -> Bool {
        guard stamp.isFinite, stamp > (callbacks.last ?? 0) else { return false }
        callbacks.append(stamp)
        return true
    }
    mutating func submittedFrame() { submitted += 1 }
    mutating func receive(_ time: Double, generation id: UInt64) {
        guard id == generation else { stale += 1; return }
        guard time.isFinite, time > 0 else { rejected += 1; return }
        presented.append(time)
    }
    var sortedTimes: [Double] { Array(Set(presented)).sorted() }
    var intervals: [Double] {
        let t = sortedTimes
        return zip(t.dropFirst(), t).map { ($0 - $1) * 1000 }
    }
    static func rate(_ times: [Double]) -> Double? {
        guard times.count > 1, let first=times.first, let last=times.last, last > first else { return nil }
        return Double(times.count-1)/(last-first)
    }
    var coverage: Double { submitted > 0 ? Double(sortedTimes.count)/Double(submitted) : 0 }
    var p95: Double? {
        let samples = intervals.sorted()
        return samples.isEmpty ? nil : samples[Int(ceil(Double(samples.count)*0.95))-1]
    }
    var reliable: Bool {
        guard callbacks.count >= 24, let start=callbacks.first, let end=callbacks.last else { return false }
        return end-start >= 3.95 && sortedTimes.count >= 24 && coverage >= 0.95
            && Double(submitted) >= Double(callbacks.count)*0.95 && submitted <= callbacks.count
    }
    static func request(_ index:Int, limit:Int) -> Int? {
        guard index==1 || index==2, limit>0 else{return nil}
        return index==1 ? min(60,limit) : limit
    }
    static func peak(enabled:Bool,current:Double,maximum:Double) -> Double {
        guard enabled, current.isFinite, maximum.isFinite else{return 1}
        return max(1,min(2,min(current,maximum)))
    }
}

// Six fixed gray steps. The first four include SDR reference white. When EDR
// is requested the last two stay within both live headroom and the 2x cap.
final class StudioSteps {
    static let width=264, height=28
    static func levels(_ peak:Double) -> [Float16] {
        let bound=StudioSample.peak(enabled:true,current:peak,maximum:2)
        let rounded=Float16(bound)
        let top=Double(rounded)>bound ? rounded.nextDown:rounded
        return [0.04,0.18,0.5,1,min(top,1.5),top]
    }
    static func pixels(_ peak:Double) -> [SIMD4<Float16>] {
        let levels=levels(peak)
        var row=[SIMD4<Float16>]()
        for x in 0..<width {
            let v:Float16 = (x%44==43 && x<width-1) ? 0 : levels[x/44]
            row.append(SIMD4<Float16>(v,v,v,1))
        }
        return Array(repeating:row,count:height).flatMap{$0}
    }
    private let worker=DispatchQueue(label:"display.check.steps",qos:.userInitiated)
    private let permits=DispatchSemaphore(value:2)
    private let commands: MTLCommandQueue
    private var data:MTLBuffer?
    private var last:Double = -1
    init?(_ device:MTLDevice) {
        guard let queue=device.makeCommandQueue() else{return nil}
        commands=queue
    }
    func encode(_ command:MTLCommandBuffer,target:MTLTexture,peak:Double) -> Bool {
        guard target.pixelFormat == .rgba16Float, target.width==Self.width,
              target.height==Self.height else{return false}
        if data==nil || peak != last {
            data=Self.pixels(peak).withUnsafeBytes { bytes in
                commands.device.makeBuffer(bytes:bytes.baseAddress!,length:bytes.count,options:.storageModeShared)
            }
            last=peak
        }
        guard let src=data, let copy=command.makeBlitCommandEncoder() else{return false}
        let row=Self.width*8
        copy.copy(from:src,sourceOffset:0,sourceBytesPerRow:row,sourceBytesPerImage:row*Self.height,
                  sourceSize:MTLSize(width:Self.width,height:Self.height,depth:1),to:target,
                  destinationSlice:0,destinationLevel:0,destinationOrigin:MTLOrigin(x:0,y:0,z:0))
        copy.endEncoding()
        return true
    }
    // nextDrawable may block. Do not call it on the event loop, and never
    // accumulate more than two queued or in-flight submissions.
    func draw(layer:CAMetalLayer,peak:Double,completion:@escaping (Double)->Void) -> Bool {
        guard permits.wait(timeout:.now()) == .success else{return false}
        worker.async { [self] in
            autoreleasepool {
                guard let frame=layer.nextDrawable(),let command=commands.makeCommandBuffer(),
                      encode(command,target:frame.texture,peak:peak) else{
                    permits.signal()
                    DispatchQueue.main.async { completion(0) }
                    return
                }
                frame.addPresentedHandler { drawable in
                    let time=drawable.presentedTime
                    DispatchQueue.main.async { completion(time) }
                }
                command.addCompletedHandler { [permits] _ in permits.signal() }
                command.present(frame)
                command.commit()
            }
        }
        return true
    }
}

// AppKit's cached views omit drawable contents. Put a clipped SDR reference
// underneath the Metal layer so print and snapshot output identifies its range.
private final class StudioStripReference:NSView {
    override func draw(_ dirtyRect:NSRect) {
        let levels=StudioSteps.levels(1)
        for (index,value) in levels.enumerated() {
            let v=CGFloat(value)
            let srgb=1.055*pow(v,1/2.4)-0.055
            NSColor(srgbRed:srgb,green:srgb,blue:srgb,alpha:1).setFill()
            NSRect(x:index*44,y:0,width:index==5 ? 44:43,height:28).fill()
        }
        let text="SDR copy" as NSString
        let box=NSRect(x:6,y:6,width:61,height:16)
        StudioInk.base.withAlphaComponent(0.9).setFill()
        NSBezierPath(roundedRect:box,xRadius:4,yRadius:4).fill()
        text.draw(at:NSPoint(x:11,y:7),withAttributes:[.font:NSFont.systemFont(ofSize:10,weight:.medium),.foregroundColor:StudioInk.white])
    }
}

private final class StudioIntervalGraph:NSView {
    var values=[Double]() { didSet { needsDisplay=true } }
    override func draw(_ dirtyRect:NSRect) {
        StudioInk.base.setFill()
        NSBezierPath(roundedRect:bounds,xRadius:7,yRadius:7).fill()
        let w=bounds.width-16, h=bounds.height-12
        for line in [8.333,16.667,25.0] {
            StudioInk.soft.withAlphaComponent(0.14).setFill()
            NSRect(x:8,y:6+CGFloat(line/33.333)*h,width:w,height:1).fill()
        }
        guard !values.isEmpty else{
            ("Run a test to plot frame intervals" as NSString).draw(at:NSPoint(x:15,y:16),withAttributes:[
                .foregroundColor:StudioInk.soft,.font:NSFont.systemFont(ofSize:11)])
            return
        }
        let count=min(60,values.count)
        for i in 0..<count {
            let bin=values[(i*values.count/count)..<((i+1)*values.count/count)]
            let value=bin.max() ?? 0
            let x=CGFloat(i)*w/CGFloat(count)
            (value>17.5 ? StudioInk.pink : StudioInk.cyan).setFill()
            NSRect(x:8+x,y:6,width:max(1,w/CGFloat(count)-1),
                   height:max(1,CGFloat(min(1,value/33.333))*h)).fill()
        }
    }
}

// Identity and output policy change together. Headroom alone varies while a
// layer is active, so it must not restart an otherwise valid measurement.
struct StudioScreenID: Equatable {
    let number: Int, scale: Int, maximumHz: Int, supportsEDR: Bool
    @MainActor static func read(_ screen:NSScreen) -> Self {
        let n=screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        return Self(number:n?.intValue ?? -1,scale:screen.backingScaleFactor>=1.5 ? 2:1,
                    maximumHz:screen.maximumFramesPerSecond,
                    supportsEDR:screen.maximumPotentialExtendedDynamicRangeColorComponentValue>1)
    }
}

final class StudioDisplayCheck:NSView {
    override var isFlipped:Bool { true }
    private let requests=NSSegmentedControl()
    private let start=NSButton(title:"Run 4 s test",target:nil,action:nil)
    private let highlights=NSButton(checkboxWithTitle:"EDR highlights",target:nil,action:nil)
    private let graph=StudioIntervalGraph()
    private let frames=NSTextField(labelWithString:"")
    private let timing=NSTextField(labelWithString:"")
    private let note=NSTextField(labelWithString:"")
    private let range=NSTextField(labelWithString:"")
    private let surface=StudioStripReference()
    private var output:CAMetalLayer?
    private var steps:StudioSteps?
    private var identity:StudioScreenID?
    private var timer:Timer?
    private var unlink:(()->Void)?
    private var generation:UInt64=0
    private var started:Double=0, finishAt:Double?
    private var lastUI:Double=0
    private var lastSubmittedPeak:Double?
    private(set) var sample=StudioSample(generation:0)
    private(set) var peak=1.0
    private(set) var active=false
    private(set) var running=false
    var readHeader:(()->Void)?
    private var visible:Bool {
        guard let w=window else{return false}
        return active && !isHiddenOrHasHiddenAncestor && w.isVisible && !w.isMiniaturized
            && w.occlusionState.contains(.visible) && w.screen != nil
    }
    override init(frame:NSRect) {
        super.init(frame:frame)
        wantsLayer=true
        layer?.backgroundColor=StudioInk.panel.cgColor
        layer?.cornerRadius=15
        func put(_ v:NSView,_ x:Int,_ y:Int,_ w:Int,_ h:Int){
            v.frame=NSRect(x:x,y:y,width:w,height:h);addSubview(v)
        }
        func label(_ name:String,_ y:Int,_ size:CGFloat=12,_ color:NSColor=StudioInk.soft,
                   _ field:NSTextField?=nil,_ height:Int=20) {
            let item=field ?? NSTextField(labelWithString:"")
            item.stringValue=name
            item.font=NSFont.systemFont(ofSize:size,weight:size>13 ? .semibold:.medium)
            item.textColor=color
            item.lineBreakMode = .byTruncatingTail
            put(item,21,y,264,height)
        }
        label("Display check",16,17,StudioInk.white)
        label("Refresh request",47)
        requests.segmentCount=3
        requests.trackingMode = .selectOne
        for (i,s) in ["Auto","60 Hz","Max"].enumerated(){requests.setLabel(s,forSegment:i)}
        requests.setAccessibilityLabel("Requested refresh rate")
        requests.selectedSegment=0;requests.segmentDistribution = .fillEqually
        requests.target=self;requests.action = #selector(changeRate)
        put(requests,19,66,268,27)
        start.target=self;start.action = #selector(run)
        put(start,17,99,272,30)
        label("—",139,17,StudioInk.cyan,frames,24)
        label("—",164,11,StudioInk.soft,timing)
        graph.setAccessibilityLabel("Presented frame intervals in milliseconds")
        graph.toolTip="Highest interval per group, with guides at 8.3, 16.7 and 25 ms."
        put(graph,21,186,264,46)
        label("",241,11,StudioInk.soft,note,34)
        note.maximumNumberOfLines=2;note.lineBreakMode = .byWordWrapping
        highlights.target=self;highlights.action = #selector(switchEDR)
        highlights.toolTip="Only the last two steps may exceed reference white. The picture stays SDR."
        put(highlights,19,281,268,23)
        surface.wantsLayer=true;surface.layer?.backgroundColor=StudioInk.base.cgColor
        put(surface,21,314,264,28)
        for (index,title) in ["4%","18%","50%","1×","1.5×","2×"].enumerated() {
            let step=NSTextField(labelWithString:title)
            step.alignment = .center;step.textColor=StudioInk.soft;step.font=NSFont.systemFont(ofSize:11,weight:.medium)
            put(step,21+index*44,347,44,16)
        }
        label("",375,12,StudioInk.white,range)
        label("Peak capped at 2× reference white",398,11)
        reset("Run the test with this window visible.")
    }
    required init?(coder:NSCoder){fatalError("Use init(frame:)")}
    private func reset(_ message:String){
        generation &+= 1
        unlink?();unlink=nil;running=false;finishAt=nil
        sample=StudioSample(generation:generation)
        frames.stringValue="Ready to measure"
        timing.stringValue="Metal presentation timestamps"
        graph.values=[];note.stringValue=message
        start.title="Run 4 s test"
        requests.isEnabled=true
        updateButtons()
    }
    private func updateButtons() {
        start.isEnabled=visible && steps != nil && output != nil
        highlights.isEnabled = !running && identity?.supportsEDR == true && output != nil
    }
    func enter(){
        guard !active else{return}
        active=true;isHidden=false
        let tick=Timer(timeInterval:0.25,target:self,selector:#selector(poll),userInfo:nil,repeats:true)
        tick.tolerance=0.035
        timer=tick;RunLoop.main.add(tick,forMode:.common)
        poll()
    }
    func leave(){
        timer?.invalidate();timer=nil
        active=false;isHidden=true
        reset("Run the test with this window visible.")
        highlights.state = .off
        tearDown();identity=nil
    }
    private func tearDown() {
        output?.wantsExtendedDynamicRangeContent=false
        output?.removeFromSuperlayer()
        output=nil;steps=nil;peak=1;lastSubmittedPeak=nil
    }
    private func install() {
        tearDown()
        guard visible,let gpu=MTLCreateSystemDefaultDevice(),let writer=StudioSteps(gpu),
              let space=CGColorSpace(name:CGColorSpace.extendedLinearSRGB) else{
            range.stringValue="Strip unavailable";updateButtons();return
        }
        let metal=CAMetalLayer()
        metal.device=gpu;metal.pixelFormat = .rgba16Float;metal.colorspace=space
        metal.framebufferOnly=false;metal.frame=surface.bounds
        metal.drawableSize=CGSize(width:StudioSteps.width,height:StudioSteps.height)
        metal.magnificationFilter = .nearest;metal.minificationFilter = .nearest
        metal.displaySyncEnabled=true;metal.allowsNextDrawableTimeout=true
        metal.wantsExtendedDynamicRangeContent=highlights.state == .on && identity?.supportsEDR == true
        surface.layer?.addSublayer(metal)
        output=metal;steps=writer
        updateRange(force:true);updateButtons()
    }
    private func updateRange(force:Bool=false) {
        guard let screen=window?.screen, let output=output else{return}
        let current=Double(screen.maximumExtendedDynamicRangeColorComponentValue)
        let limit=Double(screen.maximumPotentialExtendedDynamicRangeColorComponentValue)
        let next=StudioSample.peak(enabled:output.wantsExtendedDynamicRangeContent,current:current,maximum:limit)
        let changed=next != lastSubmittedPeak
        peak=next
        let text=next>1 ? String(format:"EDR strip    ·    %.2f× peak",next) :
            (highlights.state == .on ? "SDR    ·    waiting for headroom" : "SDR    ·    1.00× reference white")
        if range.stringValue != text {range.stringValue=text}
        if (force || changed) && !running {
            let issued=steps?.draw(layer:output,peak:peak){[weak self,weak output] stamp in
                guard let self=self,let layer=output,self.output===layer,!self.running else{return}
                if stamp<=0 {self.range.stringValue="No strip presentation timestamp"}
            }
            if issued==true {lastSubmittedPeak=peak}
        }
    }
    func screenChanged() {
        guard active else{return}
        guard visible,let screen=window?.screen else{
            if output != nil || running {
                reset("Visibility lost. Show the window and run again.")
                tearDown();identity=nil
            }
            updateButtons();return
        }
        updateScreen(StudioScreenID.read(screen))
    }
    private func updateScreen(_ next:StudioScreenID) {
        if identity != next {
            let moved=identity != nil
            identity=next
            if !next.supportsEDR || moved {highlights.state = .off}
            reset(moved ? "Screen changed. Start a new measurement." : "Measures this test strip only.")
            install()
        }
        updateButtons()
    }
    @objc private func poll(){
        guard active else{return}
        screenChanged()
        guard visible else{return}
        updateRange();readHeader?()
        if running {
            let now=CACurrentMediaTime()
            if let end=finishAt {
                if now-end>=0.25 {finish()}
            } else if now-started>6 {reset("No complete sample. Check visibility and retry.")}
        }
    }
    @objc private func changeRate(){
        reset("Refresh is a request. macOS selects the cadence.")
    }
    @objc private func switchEDR(){
        guard !running else{return}
        reset("Wait for the strip to settle before measuring.")
        install()
    }
    @objc private func run(){
        if running {reset("Stopped. Run again to measure.");return}
        screenChanged()
        guard visible,output != nil,let identity=identity else{return}
        guard #available(macOS 14,*) else{note.stringValue="This test needs macOS 14 or newer.";return}
        reset("Measuring the gray strip only…")
        let link=displayLink(target:self,selector:#selector(frame(_:)))
        if let hz=StudioSample.request(requests.selectedSegment,limit:identity.maximumHz) {
            let preferred=Float(hz)
            link.preferredFrameRateRange=CAFrameRateRange(minimum:min(30,preferred),maximum:preferred,preferred:preferred)
        }
        running=true
        start.title="Stop";requests.isEnabled=false;highlights.isEnabled=false
        started=CACurrentMediaTime();lastUI=0
        unlink={link.invalidate()}
        link.add(to:.main,forMode:.common)
    }
    @available(macOS 14,*)
    @objc private func frame(_ link:CADisplayLink){
        guard running,finishAt==nil else{return}
        guard visible,let screen=window?.screen,StudioScreenID.read(screen)==identity,
              let layer=output,let writer=steps else{screenChanged();return}
        let stamp=link.timestamp
        guard sample.record(stamp) else{return}
        let id=generation
        if writer.draw(layer:layer,peak:peak,completion:{[weak self] value in
            guard let self=self,self.running,id==self.generation else{return}
            self.sample.receive(value,generation:id)
        }) { sample.submittedFrame();lastSubmittedPeak=peak }
        let duration=stamp-(sample.callbacks.first ?? stamp)
        if stamp-lastUI>=0.25 {
            lastUI=stamp;updateSummary(final:false)
        }
        if duration>=4 {
            unlink?();unlink=nil;finishAt=CACurrentMediaTime()
        }
    }
    private func finish() {
        running=false;finishAt=nil
        start.title="Run again";requests.isEnabled=true;updateButtons()
        updateSummary(final:true)
    }
    private func updateSummary(final:Bool) {
        let times=sample.sortedTimes
        let rate=StudioSample.rate(times)
        let cb=StudioSample.rate(sample.callbacks)
        let text:String
        if final && !sample.reliable {text="Incomplete sample"}
        else if let rate=rate {text=String(format:"%.1f Hz presented",rate)}
        else {text="Collecting timestamps…"}
        frames.stringValue=text
        timing.stringValue=String(format:"Link %.1f Hz    ·    p95 %.2f ms",cb ?? 0,sample.p95 ?? 0)
        graph.values=sample.intervals
        note.stringValue=final ?
            "\(times.count) / \(sample.submitted) valid times    ·    \(sample.callbacks.count) link ticks\n"+(sample.reliable ? "Test strip only. Game timing is unchanged." : "Low coverage. Run again with the window visible.") :
            String(format:"Sampling %.1f of 4 s…",min(4,(sample.callbacks.last ?? 0)-(sample.callbacks.first ?? 0)))
    }
    #if STUDIO_TEST
    func testTransition(_ id:StudioScreenID){updateScreen(id)}
    var testRequestedEDR:Bool {output?.wantsExtendedDynamicRangeContent==true}
    func testRate(_ index:Int){requests.selectedSegment=index;changeRate()}
    func testEDR(_ on:Bool){if highlights.isEnabled {highlights.state=on ? .on:.off;switchEDR()}}
    func testStart(){run()}
    var testStatus:String {frames.stringValue+" "+note.stringValue}
    var testHasLayer:Bool {output != nil}
    #endif
}
