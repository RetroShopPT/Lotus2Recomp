// AmigaRecompKit / Controller Engine — explicit persistent diagnostic profiles.
import Foundation

/// Flags affecting the reported direction layout must not share a learned map.
/// The identity is refreshed on explicit save/load; never use an adapter PID alone.
struct AmigaDiagnosticProfileKey: Codable, Equatable {
    let device: AmigaSharedProfileKey
    let modeFlags: UInt8
    static func make(_ s: AmigaControllerSample, identity: AmigaBlissBoxIdentity?) -> Self? {
        guard let device=AmigaSharedProfileKey.make(s,identity:identity) else{return nil}
        return Self(device:device,modeFlags:s.blissBoxPort == nil ? 0 : (identity?.flags ?? 0)&0x90)
    }
    var filename:String { device.filename.replacingOccurrences(of:".json",with:String(format:"-%02x.json",modeFlags)) }
}

/// Bindings refer to actual host input codes, not the LLAPI art's role IDs.
struct AmigaSavedArtwork: Codable, Equatable {
    let artID:Int, fingerprint:String
    let bindings:[Int:Int]
    static func fingerprint(_ art:AmigaControllerAtlas.Art)->String {
        // Deterministic compatibility fingerprint, NOT cryptographic authentication.
        var hash:UInt64=14695981039346656037
        func feed(_ bytes: some Sequence<UInt8>){for b in bytes{hash=(hash^UInt64(b)) &* 1099511628211}}
        feed(String(art.art_id).utf8);feed([0]);feed(art.name.utf8);feed([0])
        feed(art.canonical_controls.map{UInt8(clamping:$0)});feed(art.indexed_texels)
        return String(format:"%016llx",hash)
    }
    var structurallyValid:Bool {
        (1..<96).contains(artID) && fingerprint.utf8.count==16 && UInt64(fingerprint,radix:16) != nil &&
        bindings.count<=24 && bindings.allSatisfy{(0..<24).contains($0.key) && (1...68).contains($0.value)}
    }
    func matches(_ art:AmigaControllerAtlas.Art)->Bool {
        structurallyValid && artID==art.art_id && fingerprint==Self.fingerprint(art) && art.canonical_controls.count==24 &&
        bindings.keys.allSatisfy{art.canonical_controls[$0] != 32 && art.indexed_texels.contains(UInt8(8+$0))}
    }
    static func make(_ art:AmigaControllerAtlas.Art,bindings:[Int:Int])->Self? {
        let saved=Self(artID:art.art_id,fingerprint:fingerprint(art),bindings:bindings)
        return saved.matches(art) ? saved:nil
    }
}

/// Only completed, meaningful sweeps may be saved. Applying calibration is a
/// diagnostic preview; no game input or 68K/chipset state is changed.
struct AmigaSavedCalibration: Codable, Equatable {
    let pair:Int,centerX:Double,centerY:Double,minX:Double,minY:Double,maxX:Double,maxY:Double
    let drift:Double,deadZone:Double
    let peaks:[Double]
    var valid:Bool {
        guard (0..<3).contains(pair),[centerX,centerY,minX,minY,maxX,maxY,drift,deadZone].allSatisfy({$0.isFinite}),
              hypot(centerX,centerY)<=0.35, (0...0.2).contains(drift),(0...0.5).contains(deadZone),
              minX>=(-1),minY>=(-1),maxX<=1,maxY<=1,
              centerX-minX>=0.3,maxX-centerX>=0.3,centerY-minY>=0.3,maxY-centerY>=0.3,
              peaks.count==8,peaks.allSatisfy({$0.isFinite && (0.6...2.0).contains($0)}) else{return false}
        return true
    }
    static func make(_ c:AmigaAnalogCalibration)->Self? {
        guard c.phase == .sweep,c.coveredSectors==8,let center=c.center,let lo=c.minimum,let hi=c.maximum else{return nil}
        let saved=Self(pair:c.pairIndex,centerX:center.x,centerY:center.y,minX:lo.x,minY:lo.y,maxX:hi.x,maxY:hi.y,drift:c.observedDrift,deadZone:c.deadZone,peaks:c.sectorPeaks)
        return saved.valid ? saved:nil
    }
    func adjusted(_ p:AmigaAxisPair)->AmigaAxisPair? {
        guard valid else{return nil}
        func axis(_ value:Double,_ center:Double,_ lo:Double,_ hi:Double)->Double {
            let delta=value-center,scale=delta<0 ? center-lo:hi-center
            return max(-1,min(1,delta/scale))
        }
        let x=axis(p.x,centerX,minX,maxX),y=axis(p.y,centerY,minY,maxY),r=hypot(x,y)
        if r<=deadZone{return AmigaAxisPair(0,0)}
        let mag=min(1,(r-deadZone)/(1-deadZone))
        return AmigaAxisPair(x/r*mag,y/r*mag)
    }
}

/// Sidecar separate from the existing global and local game profile stores.
/// Same-key concurrent writers are last-writer-wins. No old profile is deleted.
struct AmigaDiagnosticProfiles {
    struct Record:Codable,Equatable {
        let schema:Int,key:AmigaDiagnosticProfileKey
        var artwork:AmigaSavedArtwork?
        var calibrations:[Int:AmigaSavedCalibration]
        var valid:Bool {schema==1 && (artwork?.structurallyValid ?? true) && calibrations.count<=3 && calibrations.allSatisfy{$0.key==$0.value.pair && $0.value.valid}}
    }
    enum Failure:Error {case invalidRecord,keyMismatch}
    let directory:URL
    static func defaultStore() throws -> Self {
        let base=try FileManager.default.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:true)
        return Self(directory:base.appendingPathComponent("AmigaRecompKit/ControllerEngine/Diagnostics-v1",isDirectory:true))
    }
    func load(_ key:AmigaDiagnosticProfileKey)throws->Record? {
        let url=directory.appendingPathComponent(key.filename)
        guard FileManager.default.fileExists(atPath:url.path) else{return nil}
        let size=try url.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0
        guard size>0,size<=64_000 else{throw Failure.invalidRecord}
        let rec=try JSONDecoder().decode(Record.self,from:Data(contentsOf:url))
        guard rec.key==key else{throw Failure.keyMismatch}
        guard rec.valid else{throw Failure.invalidRecord}
        return rec
    }
    func update(_ key:AmigaDiagnosticProfileKey,_ edit:(inout Record)->Void)throws {
        var rec=try load(key) ?? Record(schema:1,key:key,artwork:nil,calibrations:[:])
        edit(&rec)
        guard rec.valid else{throw Failure.invalidRecord}
        let encoder=JSONEncoder();encoder.outputFormatting=[.prettyPrinted,.sortedKeys]
        let data=try encoder.encode(rec);guard data.count<=64_000 else{throw Failure.invalidRecord}
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        try data.write(to:directory.appendingPathComponent(key.filename),options:.atomic)
    }
}
