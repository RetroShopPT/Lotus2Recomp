import Foundation
import Metal

// Hardware-only parity test. No user assets or game data.
@main struct RTGMetalTest {
    enum Failure:Error {case device,command,mismatch,unexpectedAcceptance}
    static func main()throws{
        guard let device=MTLCreateSystemDefaultDevice(),let queue=device.makeCommandQueue() else{throw Failure.device}
        let renderer=try RTGPresenter(device:device)
        let saga=try SagaMetal(device:device,source:String(contentsOfFile:CommandLine.arguments[1],encoding:.utf8))
        var tested=0
        for (w,h) in [(1,1),(17,11),(320,200),(640,480),(1280,720)] {
            let layout=RTGSurfaceLayout(width:w,height:h,rowBytes:w*4+12)!
            var bytes=Data(repeating:0xA5,count:layout.byteCount)
            bytes.withUnsafeMutableBytes{(b:UnsafeMutableRawBufferPointer) in
                for y in 0..<h {for x in 0..<w {
                    let i=y*layout.rowBytes+x*4;b[i]=UInt8(truncatingIfNeeded:x*13+y);b[i+1]=UInt8(truncatingIfNeeded:y*17+x);b[i+2]=UInt8(truncatingIfNeeded:x^y);b[i+3]=255
                }}
            }
            for gpuDecode in [false,true] {
                guard let cmd=queue.makeCommandBuffer() else{throw Failure.command}
                let source:MTLTexture
                if gpuDecode {
                    guard let buffer=bytes.withUnsafeBytes({device.makeBuffer(bytes:$0.baseAddress!,length:bytes.count,options:.storageModeShared)}) else{throw Failure.device}
                    source=try saga.texture(width:w,height:h)
                    try saga.encodeDecode(cmd,source:buffer,stride:layout.rowBytes,format:.rgba32,destination:source)
                }else{source=try renderer.upload(bytes,layout:layout)}
                // Explicit integer zoom, black bars around the image.
                let tw=w*2+8,th=h*2+6
                let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:tw,height:th,mipmapped:false);d.storageMode = .shared;d.usage = [.renderTarget,.shaderRead]
                guard let target=device.makeTexture(descriptor:d) else{throw Failure.device}
                var profile=CRTProfile.clean;profile.integerScaling=true
                try renderer.encode(cmd,source:source,target:target,profile:profile)
                cmd.commit();cmd.waitUntilCompleted();guard cmd.status == .completed else{throw cmd.error ?? Failure.command}
                var out=Data(count:tw*th*4);out.withUnsafeMutableBytes{target.getBytes($0.baseAddress!,bytesPerRow:tw*4,from:MTLRegionMake2D(0,0,tw,th),mipmapLevel:0)}
                // For 1x1, the padded target permits a larger integral zoom;
                // calculate it with the same published layout contract.
                let g=layout.viewport(targetWidth:tw,targetHeight:th,profile:profile)!,n=g.integerRows!
                let ox=Int(g.x),oy=Int(g.y),vw=Int(g.width),vh=Int(g.height)
                let match=out.withUnsafeBytes{(o:UnsafeRawBufferPointer) in bytes.withUnsafeBytes{(b:UnsafeRawBufferPointer) in
                    for y in 0..<th {for x in 0..<tw{
                        let i=(y*tw+x)*4
                        if x>=ox && x<ox+vw && y>=oy && y<oy+vh {
                            let j=((y-oy)/n)*layout.rowBytes+((x-ox)/n)*4
                            if o[i] != b[j+2] || o[i+1] != b[j+1] || o[i+2] != b[j] || o[i+3] != b[j+3] {return false}
                        }else if o[i] != 0 || o[i+1] != 0 || o[i+2] != 0 || o[i+3] != 255{return false}
                    }};return true
                }}
                guard match else{throw Failure.mismatch};tested+=1
            }
        }
        do{_ = try renderer.upload(Data(count:3),layout:RTGSurfaceLayout(width:1,height:1)!);throw Failure.unexpectedAcceptance}catch PreviewError.mismatch{}
        print("PASS: \(tested) RTG Metal cases, padded CPU upload and SAGA GPU decode-to-render, exact BGRA and letterbox")
    }
}
