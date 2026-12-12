import Foundation
import Metal
enum ProbeError: Error { case invalidInput, noDevice, allocation, execution, mismatch }
func run() throws {
    let a=CommandLine.arguments
    guard a.count==4 else { throw ProbeError.invalidInput }
    let input=try Data(contentsOf:URL(fileURLWithPath:a[1]))
    let expected=try Data(contentsOf:URL(fileURLWithPath:a[2]))
    let source=try String(contentsOfFile:a[3],encoding:.utf8)
    guard input.count>=80 else { throw ProbeError.invalidInput }
    func le32(_ o:Int)->UInt32 { (0..<4).reduce(0){$0 | (UInt32(input[o+$1]) << ($1*8))} }
    var cfg=SIMD4<UInt32>(le32(0),le32(4),le32(8),le32(12))
    let w=Int(cfg.x),h=Int(cfg.y),planes=Int(cfg.z),row=Int(cfg.w)
    guard w>0,w<=512,h>0,h<=312,planes>=1,planes<=5,row*8==w,
          input.count==80+planes*row*h,expected.count==w*h*3 else {throw ProbeError.invalidInput}
    guard let device=MTLCreateSystemDefaultDevice(),let queue=device.makeCommandQueue() else {throw ProbeError.noDevice}
    let lib=try device.makeLibrary(source:source,options:nil)
    guard let fn=lib.makeFunction(name:"ocs_bitplanes") else {throw ProbeError.execution}
    let pipeline=try device.makeComputePipelineState(function:fn)
    let pbuf=input.withUnsafeBytes { b in
        device.makeBuffer(bytes:b.baseAddress!.advanced(by:80),length:planes*row*h,options:.storageModeShared)
    }
    let cbuf=input.withUnsafeBytes { b in
        device.makeBuffer(bytes:b.baseAddress!.advanced(by:16),length:64,options:.storageModeShared)
    }
    guard let pbuf=pbuf,let cbuf=cbuf,
          let out=device.makeBuffer(length:w*h*4,options:.storageModeShared),
          let cmd=queue.makeCommandBuffer(),let enc=cmd.makeComputeCommandEncoder() else {throw ProbeError.allocation}
    enc.setComputePipelineState(pipeline)
    enc.setBuffer(pbuf,offset:0,index:0)
    enc.setBuffer(cbuf,offset:0,index:1)
    enc.setBytes(&cfg,length:MemoryLayout<SIMD4<UInt32>>.stride,index:2)
    enc.setBuffer(out,offset:0,index:3)
    let group=min(pipeline.maxTotalThreadsPerThreadgroup,256)
    enc.dispatchThreads(MTLSize(width:w*h,height:1,depth:1),threadsPerThreadgroup:MTLSize(width:group,height:1,depth:1))
    enc.endEncoding();cmd.commit();cmd.waitUntilCompleted()
    guard cmd.status == .completed else {throw ProbeError.execution}
    let result=out.contents().bindMemory(to:UInt8.self,capacity:w*h*4)
    for i in 0..<w*h {
        guard result[i*4]==expected[i*3],result[i*4+1]==expected[i*3+1],
              result[i*4+2]==expected[i*3+2],result[i*4+3]==255 else {throw ProbeError.mismatch}
    }
    print("PASS: Metal device \(device.name), \(w)x\(h), \(planes) planes, \(w*h) RGBA pixels identical")
}
do { try run() } catch { fputs("Metal probe failed: \(error)\n",stderr); exit(1) }
