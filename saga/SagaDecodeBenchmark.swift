import Foundation
#if canImport(Metal) && os(macOS)
import Metal
#endif

// Deliberate off-game benchmark; no guest state, no release setting changes.
// Output JSON is diagnostic only and never loaded as runtime calibration.
private enum BenchError:Error {case failure(String)}
private struct BenchReport:Codable {let schema:Int;let platform:String;let device:String;let timing:String;let rows:[SagaDecodeMeasurement]}
private func elapsed(_ run:()throws->Void)throws->UInt64 {
    let t=DispatchTime.now().uptimeNanoseconds;try run();return max(1,DispatchTime.now().uptimeNanoseconds-t)
}
private func bytes(_ n:Int,seed:UInt64)->[UInt8]{
    var s=seed;return (0..<n).map{_ in s ^= s << 13;s ^= s >> 7;s ^= s << 17;return UInt8(truncatingIfNeeded:s)}
}
private func sample(_ variants:[()throws->Void])throws->[SagaSampleStats] {
    for _ in 0..<3 {for f in variants {try f()}}
    var all=Array(repeating:[UInt64](),count:variants.count)
    // Rotate order to mitigate systematic warmup/cooling bias.
    for i in 0..<11 {for j in 0..<variants.count {let k=(i+j)%variants.count;all[k].append(try elapsed(variants[k]))}}
    return all.map{SagaSampleStats($0)!}
}
private func cpu(_ source:[UInt8],_ palette:[UInt8],_ key:SagaDecodeKey,_ dest:inout [UInt8],_ backend:SagaCPUBackend)throws{
    let w=UInt32(key.width),h=UInt32(key.height)
    let format=SagaFormat(rawValue:UInt32(key.format.rawValue))
    let count=dest.count
    let ok=source.withUnsafeBufferPointer{s in palette.withUnsafeBufferPointer{p in dest.withUnsafeMutableBufferPointer{d in
        saga_decode_with_backend(SagaRGBA(data:d.baseAddress,bytes:count,stride:key.width*4,width:w,height:h),SagaSource(data:s.baseAddress,bytes:s.count,stride:key.sourceStride,width:w,height:h,format:format),p.baseAddress,p.count,backend)
    }}}
    guard ok==1 else{throw BenchError.failure("CPU decode rejected")}
}
#if canImport(Metal) && os(macOS)
private final class MetalBench {
    let device:MTLDevice,queue:MTLCommandQueue,engine:SagaMetal
    init(shader:String)throws {
        guard let d=MTLCreateSystemDefaultDevice(),d.hasUnifiedMemory,let q=d.makeCommandQueue() else{throw BenchError.failure("Unified-memory Metal device required")}
        device=d;queue=q;engine=try SagaMetal(device:d,source:String(contentsOfFile:shader,encoding:.utf8))
    }
    func buffer(_ bytes:[UInt8])throws->MTLBuffer {try bytes.withUnsafeBytes{b in guard let p=b.baseAddress,let result=device.makeBuffer(bytes:p,length:b.count,options:.storageModeShared)else{throw BenchError.failure("Metal buffer")};return result}}
    func ready(_ key:SagaDecodeKey,source:[UInt8],palette:[UInt8],expected:[UInt8],neonAvailable:Bool)throws->SagaDecodeMeasurement {
        let sb=try buffer(source),pb=try buffer(palette),texture=try engine.texture(width:key.width,height:key.height)
        let descriptor=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:key.width,height:key.height,mipmapped:false)
        descriptor.storageMode = .shared;descriptor.usage = [.shaderRead]
        guard let cpuTexture=device.makeTexture(descriptor:descriptor)else{throw BenchError.failure("CPU upload texture")}
        let region=MTLRegionMake2D(0,0,key.width,key.height),pitch=key.width*4
        var scalar=Array(repeating:UInt8(0),count:expected.count),neon=scalar
        func upload(_ bytes:[UInt8]){bytes.withUnsafeBytes{p in cpuTexture.replace(region:region,mipmapLevel:0,withBytes:p.baseAddress!,bytesPerRow:pitch)}}
        let format=SagaMetal.Format(rawValue:UInt32(key.format.rawValue))!
        func gpu()throws {
            guard let cb=queue.makeCommandBuffer()else{throw BenchError.failure("Metal command")}
            try engine.encodeDecode(cb,source:sb,stride:key.sourceStride,format:format,palette:pb,destination:texture)
            cb.commit();cb.waitUntilCompleted();guard cb.status == .completed else{throw BenchError.failure("Metal completion")}
        }
        var variants:[()throws->Void]=[{try cpu(source,palette,key,&scalar,SAGA_CPU_SCALAR);upload(scalar)}]
        if neonAvailable{variants.append{try cpu(source,palette,key,&neon,SAGA_CPU_NEON);upload(neon)}}
        variants.append{try gpu()}
        let stats=try sample(variants)
        guard scalar==expected,!neonAvailable || neon==expected else{throw BenchError.failure("CPU parity")}
        // Readback is ONLY a qualification check, outside all timed intervals.
        try gpu()
        let aligned=(pitch+255)&(~255)
        guard let read=device.makeBuffer(length:aligned*key.height,options:.storageModeShared),let cb=queue.makeCommandBuffer(),let blit=cb.makeBlitCommandEncoder()else{throw BenchError.failure("Metal readback allocation")}
        blit.copy(from:texture,sourceSlice:0,sourceLevel:0,sourceOrigin:MTLOrigin(x:0,y:0,z:0),sourceSize:MTLSize(width:key.width,height:key.height,depth:1),to:read,destinationOffset:0,destinationBytesPerRow:aligned,destinationBytesPerImage:aligned*key.height)
        blit.endEncoding();cb.commit();cb.waitUntilCompleted();guard cb.status == .completed else{throw BenchError.failure("Metal readback completion")}
        let r=read.contents().assumingMemoryBound(to:UInt8.self)
        let parity=expected.withUnsafeBufferPointer{p in (0..<key.height).allSatisfy{y in memcmp(r+y*aligned,p.baseAddress!+y*pitch,pitch)==0}}
        guard parity else{throw BenchError.failure("Metal parity mismatch \(key)")}
        return .init(key:key,scalar:stats[0],neon:neonAvailable ? stats[1]:nil,metal:stats.last!,neonParity:neonAvailable,metalParity:true)
    }
}
#endif
@main struct DecodeBenchmark {
    static func main()throws {
        let args=Array(CommandLine.arguments.dropFirst())
        guard args.count>=1,args.count<=2 else{throw BenchError.failure("Usage: benchmark OUTPUT.json [SagaKernels.metal]")}
        var rows=[SagaDecodeMeasurement]()
        let shapes=[(64,64),(160,100),(320,200),(640,400),(1280,720),(1920,1080)]
        let p=bytes(1024,seed:0x12345678)
        var device="CPU only (\(ProcessInfo.processInfo.operatingSystemVersionString))"
        #if canImport(Metal) && os(macOS)
        let gpu:MetalBench? = args.count==2 ? try MetalBench(shader:args[1]):nil
        if let g=gpu{device=g.device.name+" / registry \(g.device.registryID)"}
        #else
        guard args.count==1 else{throw BenchError.failure("Metal unavailable on this host")}
        #endif
        for f in SagaDecodeFormat.allCases {for (w,h) in shapes {
            let key=SagaDecodeKey(format:f,width:w,height:h,sourceStride:w*f.bpp+3,destination:.hostRGBA)
            let source=bytes(key.sourceStride*h,seed:UInt64(w*h+f.rawValue+1))
            var a=Array(repeating:UInt8(0),count:w*h*4),b=a
            let n=saga_has_neon()==1 && f.vectorized
            var runs:[()throws->Void]=[{try cpu(source,p,key,&a,SAGA_CPU_SCALAR)}]
            if n {runs.append{try cpu(source,p,key,&b,SAGA_CPU_NEON)}}
            let stats=try sample(runs)
            guard !n || a==b else{throw BenchError.failure("NEON parity mismatch")}
            rows.append(.init(key:key,scalar:stats[0],neon:n ? stats[1]:nil,metal:nil,neonParity:n,metalParity:false))
            #if canImport(Metal) && os(macOS)
            if let g=gpu{rows.append(try g.ready(.init(format:f,width:w,height:h,sourceStride:key.sourceStride,destination:.readyTexture),source:source,palette:p,expected:a,neonAvailable:n))}
            #endif
        }}
        let report=BenchReport(schema:1,platform:ProcessInfo.processInfo.operatingSystemVersionString,device:device,timing:"11 rotated wall-clock samples after 3 warmups; reused buffers, CPU conversion+upload versus Metal encode+completion for readyTexture; no timed readback; diagnostic only",rows:rows)
        let enc=JSONEncoder();enc.outputFormatting=[.prettyPrinted,.sortedKeys];try enc.encode(report).write(to:URL(fileURLWithPath:args[0]),options:.atomic)
        print("PASS: \(rows.count) measured decode workloads; \(rows.filter{$0.neonParity}.count) NEON parity; \(rows.filter{$0.metalParity}.count) Metal parity. Diagnostic JSON only.")
    }
}
