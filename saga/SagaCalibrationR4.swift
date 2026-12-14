import Foundation

// Exact workload identity: do not infer crossover from byte count alone.
// A GPU destination is sampled only when input buffers are already shared/ready.
enum SagaDestination: String, Codable, Hashable { case hostRGBA, readyTexture }
enum SagaDecodeFormat: Int, Codable, CaseIterable, Hashable {
    case clut8=0, rgb555BE, rgb555LE, rgb565BE, rgb565LE, rgb24, rgba32, bgra32
    var bpp:Int { switch self {case .clut8:return 1;case .rgb555BE,.rgb555LE,.rgb565BE,.rgb565LE:return 2;case .rgb24:return 3;default:return 4} }
    var vectorized:Bool { self != .clut8 }
}
struct SagaDecodeKey: Codable, Hashable {
    let format:SagaDecodeFormat
    let width:Int, height:Int, sourceStride:Int
    let destination:SagaDestination
    var valid:Bool { width>0 && width<=4096 && height>0 && height<=4096 && sourceStride>=width*format.bpp && sourceStride<=width*format.bpp+4096 }
}
struct SagaSampleStats: Codable, Equatable {
    let count:Int, medianNS:UInt64, p90NS:UInt64
    init?(_ samples:[UInt64]) {
        guard samples.count>=9,samples.count<=101,samples.allSatisfy({$0>0}) else{return nil}
        let sorted=samples.sorted();count=sorted.count;medianNS=sorted[count/2];p90NS=sorted[(9*count+9)/10-1]
    }
    var valid:Bool { count>=9 && count<=101 && medianNS>0 && p90NS>=medianNS }
    // Require a material median gain and no p90 regression. Compare doubles
    // to avoid integer overflow for malformed external values.
    func beats(_ base:Self)->Bool { valid && base.valid && Double(medianNS)<=Double(base.medianNS)*0.90 && p90NS<=base.p90NS }
}
struct SagaDecodeMeasurement: Codable {
    let key:SagaDecodeKey
    let scalar:SagaSampleStats
    let neon:SagaSampleStats?
    let metal:SagaSampleStats?
    let neonParity:Bool, metalParity:Bool
}
// Deliberately not Codable: no persisted report can silently activate features.
// Create from a fresh qualification run, destroy on device/path changes.
struct SagaDecodeCalibrationSession {
    let id:UUID
    let device:String
    private var entries:[SagaDecodeKey:SagaDecodeMeasurement]=[:]
    init(device:String,id:UUID=UUID()){self.device=device;self.id=id}
    mutating func record(_ m:SagaDecodeMeasurement)->Bool {
        guard m.key.valid,m.scalar.valid,entries[m.key]==nil else{return false}
        guard m.neon.map({$0.valid}) ?? true,m.metal.map({$0.valid}) ?? true else{return false}
        guard m.key.destination == .readyTexture || m.metal == nil else{return false}
        entries[m.key]=m;return true
    }
    func select(key:SagaDecodeKey,policy:SagaBackend,sessionID:UUID,device:String,detached:Bool,hostSurfaces:Bool,neonQualified:Bool,metalQualified:Bool,gpuInputsReady:Bool)->SagaExecution {
        guard policy != .original,detached,hostSurfaces else{return .original}
        guard key.valid else{return .scalar}
        let gpuAllowed=metalQualified && gpuInputsReady && key.destination == .readyTexture
        let neonAllowed=neonQualified && key.format.vectorized
        switch policy {
        case .original:return .original
        case .scalar:return .scalar
        case .neon:return neonAllowed ? .neon:.scalar
        case .metal:return gpuAllowed ? .metal:.scalar
        case .auto,.hybrid:break
        }
        guard id==sessionID,self.device==device,let m=entries[key] else{return .scalar}
        var selected=SagaExecution.scalar, baseline=m.scalar
        if neonAllowed,m.neonParity,let n=m.neon,n.beats(baseline) { selected = .neon;baseline=n }
        // Both policies require parity and comparable, exact-key latency. No
        // extrapolation and no GPU selection for a CPU-resident destination.
        if gpuAllowed,m.metalParity,let g=m.metal,g.beats(baseline) {selected = .metal}
        return selected
    }
}
