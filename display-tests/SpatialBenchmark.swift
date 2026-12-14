import Foundation
import Metal

// Synthetic RTG GPU-only benchmark. No presentation, live readback, ROM,
// private game data or automatic preference changes. Rotate paired samples.
@main struct SpatialBenchmark {
    enum Failure:Error {case device,command,timestamps}
    static func main()throws {
        guard let device=MTLCreateSystemDefaultDevice(),let queue=device.makeCommandQueue() else{throw Failure.device}
        let renderer=try RTGPresenter(device:device)
        print("D6 spatial benchmark: \(device.name); 3 warmup + 15 measured pairs; GPU milliseconds, not game FPS")
        for (w,h,tw,th) in [(320,200,960,600),(320,200,1920,1200),(640,480,1920,1440)] {
            let layout=RTGSurfaceLayout(width:w,height:h)!
            var bytes=Data(count:layout.byteCount)
            bytes.withUnsafeMutableBytes{(p:UnsafeMutableRawBufferPointer) in
                for y in 0..<h{for x in 0..<w{let i=(y*w+x)*4;p[i]=UInt8(truncatingIfNeeded:x*13+y*71);p[i+1]=UInt8(truncatingIfNeeded:x*37+y*17);p[i+2]=UInt8(truncatingIfNeeded:x^y);p[i+3]=255}}
            }
            let source=try renderer.upload(bytes,layout:layout)
            let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:tw,height:th,mipmapped:false);d.storageMode = .private;d.usage = .renderTarget
            guard let target=device.makeTexture(descriptor:d) else{throw Failure.device}
            for filter in [DisplayScaleFilter.bicubic,.lanczos2,.lanczos3] {
                var profile=CRTProfile.clean;profile.scaleFilter=filter
                var samples=[[Double](),[Double]()]
                for pair in 0..<18{for turn in 0..<2{
                    let method=(pair+turn)%2
                    guard let command=queue.makeCommandBuffer() else{throw Failure.command}
                    try renderer.encode(command,source:source,target:target,profile:profile,optimizedSampling:method==1)
                    command.commit();command.waitUntilCompleted()
                    guard command.status == .completed else{throw command.error ?? Failure.command}
                    let start=command.gpuStartTime,end=command.gpuEndTime
                    guard start.isFinite,end.isFinite,start>0,end>start else{throw Failure.timestamps}
                    if pair>=3{samples[method].append((end-start)*1000)}
                }}
                for method in 0..<2{
                    let values=samples[method].sorted()
                    print(String(format:"source=%dx%d target=%dx%d filter=%@ path=%@ gpu_median_ms=%.4f gpu_p90_ms=%.4f",w,h,tw,th,filter.key,method==1 ? "separable":"reference",values[7],values[13]))
                }
            }
        }
        print("PASS: 9 paired spatial workloads, 270 measured commands; no game FPS claim")
    }
}
