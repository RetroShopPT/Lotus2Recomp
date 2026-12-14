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
