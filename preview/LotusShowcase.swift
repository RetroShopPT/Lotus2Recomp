import Foundation

// Historical catalogue; scores are original scales, not a new average.
// Archive links are indexed by Lemon Amiga / Amiga Magazine Rack. Scan
// availability is not asserted and copyrighted pages are not distributed.
struct LotusPressReview {
    let magazine:String, edition:String, date:String, page:String, score:String, language:String
    let archive:URL?
    static let index=URL(string:"https://www.lemonamiga.com/game/lotus-turbo-challenge-2")!
    static let longplay=URL(string:"https://www.youtube.com/watch?v=oLQiwjGrEjE")!
    private static func amr(_ id:Int)->URL {URL(string:"https://amr.abime.net/review_\(id)")!}
    static let original1991:[Self]=[
        .init(magazine:"Amiga Action",edition:"25",date:"Oct 1991",page:"100",score:"95%",language:"EN",archive:amr(6179)),
        .init(magazine:"CU Amiga",edition:"October",date:"Oct 1991",page:"70",score:"93%",language:"EN",archive:amr(3801)),
        .init(magazine:"The One",edition:"37",date:"Oct 1991",page:"80",score:"91%",language:"EN",archive:amr(9058)),
        .init(magazine:"ACE",edition:"50",date:"Nov 1991",page:"52",score:"790/1000",language:"EN",archive:amr(37341)),
        .init(magazine:"Amiga Power",edition:"7",date:"Nov 1991",page:"32",score:"87%",language:"EN",archive:amr(295)),
        .init(magazine:"Génération 4",edition:"38",date:"Nov 1991",page:"102",score:"94%",language:"FR",archive:nil),
        .init(magazine:"Amiga Computing",edition:"43",date:"Dec 1991",page:"96",score:"91%",language:"EN",archive:amr(8073)),
        .init(magazine:"Amiga Format",edition:"29",date:"Dec 1991",page:"114",score:"89%",language:"EN",archive:amr(1162)),
        .init(magazine:"Amiga Joker",edition:"December",date:"Dec 1991",page:"14",score:"88%",language:"DE",archive:amr(22876)),
        .init(magazine:"Datormagazin",edition:"21/1991",date:"1991",page:"66",score:"88%",language:"SV",archive:URL(string:"https://dmzarkivet.se/pager?issue=199121&page=66")),
        .init(magazine:"Click On 16 Bit",edition:"1",date:"Dec 1991",page:"—",score:"92%",language:"",archive:nil),
        .init(magazine:"Zero",edition:"26",date:"Dec 1991",page:"35",score:"80%",language:"EN",archive:nil)
    ]
}

// Each indexed review may have its own private, user-supplied PDF. No
// downloads or scan redistribution. Reuses Game Archive validation/storage.
struct LotusPressArchive {
    let folder:URL
    init(folder:URL=LotusGameArchive.privateFolder.appendingPathComponent("Press1991",isDirectory:true)){self.folder=folder}
    func slot(_ index:Int)->LotusGameArchive? {
        guard LotusPressReview.original1991.indices.contains(index) else{return nil}
        let review=LotusPressReview.original1991[index]
        let normalized=review.magazine.folding(options:[.diacriticInsensitive,.caseInsensitive],locale:Locale(identifier:"en_US_POSIX")).lowercased()
        let key=normalized.utf8.filter{(97...122).contains($0)||(48...57).contains($0)}
        guard !key.isEmpty else{return nil}
        return LotusGameArchive(folder:folder.appendingPathComponent(String(decoding:key,as:UTF8.self),isDirectory:true))
    }
}

// UI-only deterministic timebase. Never calls or advances the guest CPU.
enum LotusShowcaseTimeline {
    static let sceneSeconds=6.0, sceneCount=4
    static let duration=sceneSeconds*Double(sceneCount)
    static func phase(_ time:Double)->Double {
        guard time.isFinite,time>=0 else{return 0}
        return time.truncatingRemainder(dividingBy:duration)
    }
    static func scene(_ time:Double)->Int {Int(phase(time)/sceneSeconds)}
    static func nextScene(_ time:Double)->Double {Double((scene(time)+1)%sceneCount)*sceneSeconds}
    static func frameIndex(_ time:Double,count:Int)->Int? {
        guard count>0,count<=LotusAttractCapture.maxFrames else{return nil}
        let duration=Double(count)*LotusAttractCapture.interval
        let t=time.isFinite && time>=0 ? time.truncatingRemainder(dividingBy:duration):0
        return min(count-1,Int(t/LotusAttractCapture.interval))
    }
}

// Main-thread, opt-in capture of already-rendered, valid guest RGBA frames.
// No disk, audio, guest input, replay injection or CPU scheduling. At most
// 96 immutable 320x200 RGBA frames (23.44 MiB). Samples are never backfilled.
struct LotusAttractCapture {
    static let width=320,height=200,bytes=320*200*4
    static let interval=0.125,duration=12.0,maxFrames=96
    private(set) var frames=[Data]()
    private var started:Double?,nextSample=0.0,lastSequence:UInt64?
    var recording:Bool{started != nil}
    mutating func start(now:Double)->Bool {
        guard now.isFinite,now>=0,now+Self.duration>now else{return false}
        frames.removeAll(keepingCapacity:false);started=now;nextSample=now;lastSequence=nil;return true
    }
    mutating func stop(){started=nil;lastSequence=nil}
    mutating func clear(){stop();frames.removeAll(keepingCapacity:false)}
    mutating func expire(now:Double){
        guard let begin=started else{return}
        if !now.isFinite || now<begin || now-begin>=Self.duration{stop()}
    }
    @discardableResult mutating func offer(_ data:Data,now:Double,sequence:UInt64,valid:Bool)->Bool {
        expire(now:now)
        guard recording,valid,data.count==Self.bytes,now>=nextSample,
              lastSequence.map({sequence>$0}) ?? true,frames.count<Self.maxFrames else{return false}
        frames.append(data);lastSequence=sequence;nextSample=now+Self.interval
        if frames.count>=Self.maxFrames{stop()}
        return true
    }
}

/// Host-only attraction plan; all 12 press scores are included even without a capture.
struct LotusAttractPlan {
    let playlist:InterfaceAttractPlaylist
    init(frameCount:Int){
        let count=min(LotusAttractCapture.maxFrames,max(0,frameCount))
        var segments:[InterfaceAttractPlaylist.Segment]=[.init("intro",seconds:LotusShowcaseTimeline.duration),.init("press",seconds:Double(LotusPressReview.original1991.count)*2)]
        if count>0 {segments.append(.init("replay",seconds:Double(count)*LotusAttractCapture.interval))}
        playlist=InterfaceAttractPlaylist(segments)!
    }
    func next(_ time:Double)->Double {
        let current=playlist.position(time)
        let unit=current.id == "intro" ? LotusShowcaseTimeline.sceneSeconds : current.id == "press" ? 2 : LotusAttractCapture.interval
        let start=playlist.segments.prefix(while:{$0.id != current.id}).reduce(0){$0+$1.seconds}
        let end=start+(playlist.segments.first(where:{$0.id == current.id})?.seconds ?? unit)
        let cue=min(end,start+(floor(current.elapsed/unit)+1)*unit)
        return cue>=playlist.duration ? 0:cue
    }
}
