import Foundation
import Metal

/// Host-only graphics operations. No guest memory, clock, IRQ or DMA mutation.
/// Caller owns ordering, resource lifetime and exclusive writes until GPU completion.
final class SagaMetal {
    enum Failure: Error { case invalid, pipeline, encoder, allocation }
    enum Format: UInt32, CaseIterable {
        case clut8=0, rgb555BE, rgb555LE, rgb565BE, rgb565LE, rgb24, rgba32, bgra32
        var bytesPerPixel: Int { switch self { case .clut8: return 1; case .rgb555BE,.rgb555LE,.rgb565BE,.rgb565LE: return 2; case .rgb24: return 3; default: return 4 } }
    }
    let device: MTLDevice
    private let decodePSO: MTLComputePipelineState, pipPSO: MTLComputePipelineState, logicPSO: MTLComputePipelineState
    private let dummyPalette: MTLBuffer
    init(device: MTLDevice, library: MTLLibrary) throws {
        self.device=device
        func pipeline(_ name: String) throws -> MTLComputePipelineState {
            guard let fn=library.makeFunction(name:name) else { throw Failure.pipeline }
            return try device.makeComputePipelineState(function:fn)
        }
        decodePSO=try pipeline("saga_decode_rgba"); pipPSO=try pipeline("saga_pip_rgba"); logicPSO=try pipeline("saga_minterm_bytes")
        guard let dummy=device.makeBuffer(length:4,options:.storageModeShared) else { throw Failure.allocation }
        dummy.contents().initializeMemory(as:UInt8.self,repeating:0,count:4); dummyPalette=dummy
    }
    convenience init(device: MTLDevice, source: String) throws {
        try self.init(device:device,library:device.makeLibrary(source:source,options:nil))
    }
    func texture(width:Int,height:Int) throws -> MTLTexture {
        guard width>0,height>0,width<=16384,height<=16384 else { throw Failure.invalid }
        let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:width,height:height,mipmapped:false)
        d.storageMode = .private; d.usage = [.shaderRead,.shaderWrite]
        guard let t=device.makeTexture(descriptor:d) else { throw Failure.allocation };return t
    }
    private func valid(_ t:MTLTexture) -> Bool {
        t.device === device && t.textureType == .type2D && t.pixelFormat == .rgba8Unorm && t.sampleCount == 1 && t.mipmapLevelCount == 1
    }
    private func grid(_ e:MTLComputeCommandEncoder,_ p:MTLComputePipelineState,_ w:Int,_ h:Int) {
        let x=min(p.threadExecutionWidth,p.maxTotalThreadsPerThreadgroup),y=max(1,min(8,p.maxTotalThreadsPerThreadgroup/x))
        e.dispatchThreads(MTLSize(width:w,height:h,depth:1),threadsPerThreadgroup:MTLSize(width:x,height:y,depth:1))
    }
    /// Decodes straight into a GPU-resident RGBA8 texture, suitable for CRT/Metal rendering.
    func encodeDecode(_ cb:MTLCommandBuffer,source:MTLBuffer,stride:Int,format:Format,palette:MTLBuffer?=nil,destination t:MTLTexture) throws {
        guard cb.device === device,source.device === device,valid(t),t.usage.contains(.shaderWrite),stride>0,stride<=Int(UInt32.max) else { throw Failure.invalid }
        let (row,o1)=t.width.multipliedReportingOverflow(by:format.bytesPerPixel)
        let (rows,o2)=(t.height-1).multipliedReportingOverflow(by:stride)
        let (span,o3)=rows.addingReportingOverflow(row)
        guard !o1,!o2,!o3,stride>=row,span<=source.length,span<=Int(UInt32.max) else { throw Failure.invalid }
        if format == .clut8 { guard let p=palette,p.device === device,p.length>=1024 else { throw Failure.invalid } }
        guard let e=cb.makeComputeCommandEncoder() else { throw Failure.encoder };defer{e.endEncoding()}
        var p=SIMD4<UInt32>(UInt32(t.width),UInt32(t.height),UInt32(stride),format.rawValue)
        e.setComputePipelineState(decodePSO);e.setBuffer(source,offset:0,index:0);e.setBuffer(format == .clut8 ? palette! : dummyPalette,offset:0,index:1)
        e.setBytes(&p,length:MemoryLayout.size(ofValue:p),index:2);e.setTexture(t,index:0);grid(e,decodePSO,t.width,t.height)
    }
    /// Opaque clipped copy, matching saga_pip. Distinct nonaliasing textures required.
    func encodePIP(_ cb:MTLCommandBuffer,source s:MTLTexture,destination d:MTLTexture,x:Int32,y:Int32) throws {
        guard cb.device === device,valid(s),valid(d),s !== d,s.usage.contains(.shaderRead),d.usage.contains(.shaderWrite) else { throw Failure.invalid }
        let left=max(0,Int64(x)),top=max(0,Int64(y)),right=min(Int64(d.width),Int64(x)+Int64(s.width)),bottom=min(Int64(d.height),Int64(y)+Int64(s.height))
        guard right>left,bottom>top else {return}
        var origins=SIMD4<UInt32>(UInt32(left-Int64(x)),UInt32(top-Int64(y)),UInt32(left),UInt32(top))
        var extent=SIMD2<UInt32>(UInt32(right-left),UInt32(bottom-top))
        guard let e=cb.makeComputeCommandEncoder() else {throw Failure.encoder};defer{e.endEncoding()}
        e.setComputePipelineState(pipPSO);e.setTexture(s,index:0);e.setTexture(d,index:1)
        e.setBytes(&origins,length:MemoryLayout.size(ofValue:origins),index:0);e.setBytes(&extent,length:MemoryLayout.size(ofValue:extent),index:1)
        grid(e,pipPSO,Int(extent.x),Int(extent.y))
    }
    /// Batched byte-wide logical operations, not a timing-accurate Amiga Blitter.
    func encodeMinterm(_ cb:MTLCommandBuffer,a:MTLBuffer,b:MTLBuffer,c:MTLBuffer,d:MTLBuffer,count:Int,table:UInt8) throws {
        guard cb.device === device,count>=0,count<=Int(UInt32.max),d !== a,d !== b,d !== c,[a,b,c,d].allSatisfy({$0.device === device && $0.length>=count}) else {throw Failure.invalid}
        guard count>0 else {return}
        guard let e=cb.makeComputeCommandEncoder() else {throw Failure.encoder};defer{e.endEncoding()}
        var p=SIMD2<UInt32>(UInt32(count),UInt32(table));e.setComputePipelineState(logicPSO)
        for (i,b) in [a,b,c,d].enumerated(){e.setBuffer(b,offset:0,index:i)}
        e.setBytes(&p,length:MemoryLayout.size(ofValue:p),index:4)
        e.dispatchThreads(MTLSize(width:count,height:1,depth:1),threadsPerThreadgroup:MTLSize(width:logicPSO.threadExecutionWidth,height:1,depth:1))
    }
}
