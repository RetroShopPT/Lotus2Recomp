import Foundation

// Host presentation clock only, deterministic when seeded for testing.
enum InterfaceDemoScene:Int,CaseIterable {
    case stars, copper, tunnel, plasma, vectors
    var title:String {["STARFIELD","COPPER SINUS","DOT TUNNEL","PLASMA","VECTOR CUBE"][rawValue]}
    var colors:[UInt32] {
        switch self {
        case .stars:return [0x071329,0x203D81,0x15133A]
        case .copper:return [0x180C24,0x662651,0x231435]
        case .tunnel:return [0x080E27,0x314478,0x15192F]
        case .plasma:return [0x160D2F,0x433178,0x202148]
        case .vectors:return [0x091E28,0x18505B,0x0B172D]
        }
    }
    var accent:UInt32 {[0x57E5FF,0xFFD05A,0xB49AFF,0xFF81DC,0x69FFE0][rawValue]}
    var message:String {
        switch self {
        case .stars:return "GREETINGS TO THE AMIGA SCENE  //  KEEP THE PIXELS ALIVE"
        case .copper:return "COPPER BARS  //  MAGNETIC FIELDS  //  GREMLIN GRAPHICS  //  1991"
        case .tunnel:return "ULTIMATE LOTUS II  //  68K TO ARM64  //  NEO68K"
        case .plasma:return "AMIGARECOMPKIT  //  METAL  //  PAULA  //  BUILT FOR THE MAC"
        case .vectors:return "RESPECT TO THE OLD SCHOOL  //  RETROBYTE  //  ULTIMATE MISTER"
        }
    }
}

// Desired host animation refresh, never the guest clock or the game FPS.
enum InterfaceDemoRate:Int,CaseIterable {
    case automatic=0, hz60=60, hz120=120
    var title:String {
        switch self{case .automatic:return "Auto (ProMotion)";case .hz60:return "60 Hz";case .hz120:return "120 Hz"}
    }
    func target(screenMaximum:Int,nativeLink:Bool)->Int{
        let maximum=screenMaximum>0 ? min(screenMaximum,120):60
        return min(maximum,self == .hz60 || !nativeLink ? 60:120)
    }
    static func selfTest(){
        var checks=0
        for mode in allCases {for maximum in -5...240 {for native in [false,true]{
            let expected=min(maximum>0 ? min(maximum,120):60,mode == .hz60 || !native ? 60:120)
            precondition(mode.target(screenMaximum:maximum,nativeLink:native)==expected);checks+=1
        }}}
        print("PASS: Demo refresh selection, 60/120/Auto, screen and fallback limits — \(checks) assertions")
    }
}

// Continuous effects math shared by the renderer and portable tests.
enum InterfaceDemoMotion {
    static func smoothstep(_ x:Double)->Double{
        let t=min(1,max(0,x.isFinite ? x:0));return t*t*(3-2*t)
    }
    static func tunnelEnvelope(_ depth:Double)->Double{
        guard depth.isFinite,(0...1).contains(depth) else{return 0}
        return smoothstep(depth/0.18)*smoothstep((1-depth)/0.18)
    }
    static func mixedRGB(_ a:UInt32,_ b:UInt32,_ fraction:Double)->UInt32{
        let t=min(1,max(0,fraction.isFinite ? fraction:0))
        var out:UInt32=0
        for shift in [0,8,16]{
            let x=Double((a>>shift)&255),y=Double((b>>shift)&255)
            out |= UInt32((x+(y-x)*t).rounded())<<shift
        }
        return out
    }
    static func selfTest(){
        var checks=0
        for i in 0...10000{
            let x=Double(i)/10000
            let e=tunnelEnvelope(x)
            precondition(e.isFinite && (0...1).contains(e));checks+=1
            precondition(abs(e-tunnelEnvelope(1-x))<1e-12);checks+=1
            let c=mixedRGB(0x000000,0xFFFFFF,x)
            precondition((c&255)==((c>>8)&255) && (c&255)==((c>>16)&255));checks+=1
            if i>0{
                let p=mixedRGB(0,0xFFFFFF,Double(i-1)/10000)
                precondition((c&255)>=(p&255) && (c&255)-(p&255)<=1);checks+=1
            }
        }
        precondition(tunnelEnvelope(0)==0 && tunnelEnvelope(1)==0 && tunnelEnvelope(.nan)==0)
        precondition(mixedRGB(0x123456,0xABCDEF,0)==0x123456 && mixedRGB(0x123456,0xABCDEF,1)==0xABCDEF)
        print("PASS: Continuous demo plasma gradients and tunnel fade envelope — \(checks+2) assertions")
    }
}

struct InterfaceDemoDirector {
    static let duration=18.0
    private var rng:UInt64
    private var bag:[InterfaceDemoScene]=[]
    private(set) var scene:InterfaceDemoScene = .stars
    private(set) var elapsed:Double=0
    init(seed:UInt64){rng=seed;refill(avoiding:nil);scene=bag.removeLast()}
    private mutating func random(_ bound:Int)->Int{
        rng &+= 0x9E3779B97F4A7C15
        var z=rng;z=(z^(z>>30)) &* 0xBF58476D1CE4E5B9;z=(z^(z>>27)) &* 0x94D049BB133111EB
        return Int((z^(z>>31)) % UInt64(bound))
    }
    private mutating func refill(avoiding previous:InterfaceDemoScene?){
        bag=InterfaceDemoScene.allCases
        for i in stride(from:bag.count-1,through:1,by:-1){let j=random(i+1);bag.swapAt(i,j)}
        if bag.last==previous{bag.swapAt(0,bag.count-1)}
    }
    mutating func next(){
        if bag.isEmpty{refill(avoiding:scene)}
        scene=bag.removeLast();elapsed=0
    }
    @discardableResult mutating func tick(_ delta:Double)->Bool {
        guard delta.isFinite,delta>0 else{return false}
        elapsed += min(delta,0.15)
        guard elapsed>=Self.duration else{return false}
        next();return true
    }
    static func canAnimate(enabled:Bool,demoscene:Bool,visible:Bool,key:Bool,active:Bool,reduced:Bool)->Bool {
        enabled && demoscene && visible && key && active && !reduced
    }
    static func selfTest(){
        var checks=0
        for seed in UInt64(0)..<256{
            var director=Self(seed:seed),previous:InterfaceDemoScene?
            var bag=Set<InterfaceDemoScene>()
            for i in 0..<100 {
                precondition(previous != director.scene);checks+=1
                precondition(bag.insert(director.scene).inserted);checks+=1
                if i%5==4{precondition(bag.count==5);bag.removeAll();checks+=1}
                previous=director.scene;director.next()
            }
            precondition(!director.tick(.nan) && !director.tick(-1) && director.elapsed==0);checks+=1
            _=director.tick(999999);precondition(director.elapsed==0.15);checks+=1
            let scene=director.scene
            for _ in 0..<200{if director.tick(0.1){break}}
            precondition(scene != director.scene && director.elapsed==0);checks+=1
        }
        for bits in 0..<64{
            precondition(canAnimate(enabled:bits&1 != 0,demoscene:bits&2 != 0,visible:bits&4 != 0,key:bits&8 != 0,active:bits&16 != 0,reduced:bits&32 != 0)==(bits==31));checks+=1
        }
        print("PASS: Demo Director shuffle bags, no repeats, bounded clock, visibility policy — \(checks) assertions")
    }
}
