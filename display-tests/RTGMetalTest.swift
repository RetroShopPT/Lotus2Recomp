import Foundation
import Metal

// Hardware-only parity test. No user assets or game data.
@main struct RTGMetalTest {
    enum Failure:Error {case device,command,mismatch,unexpectedAcceptance}
    static func main()throws{
        guard let device=MTLCreateSystemDefaultDevice(),let queue=device.makeCommandQueue() else{throw Failure.device}
        let renderer=try RTGPresenter(device:device)
        let saga=try SagaMetal(device:device,source:String(contentsOfFile:CommandLine.arguments[1],encoding:.utf8))
        try checkScaleFilters(device:device,queue:queue,renderer:renderer)
        try checkPool(device:device,queue:queue,renderer:renderer)
        try checkGlow(device:device,queue:queue,renderer:renderer)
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

    static func checkPool(device:MTLDevice,queue:MTLCommandQueue,renderer:RTGPresenter)throws{
        let layout=RTGSurfaceLayout(width:17,height:11,rowBytes:80)!
        let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:17,height:11,mipmapped:false);d.storageMode = .shared;d.usage = .renderTarget
        guard let a=device.makeTexture(descriptor:d),let b=device.makeTexture(descriptor:d),let first=queue.makeCommandBuffer(),let second=queue.makeCommandBuffer() else{throw Failure.device}
        let red=Data(repeating:31,count:layout.byteCount),blue=Data(repeating:201,count:layout.byteCount)
        try renderer.encodeUploaded(first,data:red,layout:layout,target:a,profile:.clean,pooled:true)
        try renderer.encodeUploaded(second,data:blue,layout:layout,target:b,profile:.clean,pooled:true)
        guard renderer.texturePoolStats.active==2 && renderer.texturePoolStats.created==2 else{throw Failure.mismatch}
        first.commit();second.commit();first.waitUntilCompleted();second.waitUntilCompleted()
        guard first.status == .completed,second.status == .completed else{throw Failure.command}
        func verify(_ target:MTLTexture,_ expected:UInt8)throws{
            var bytes=Data(count:17*11*4)
            bytes.withUnsafeMutableBytes{target.getBytes($0.baseAddress!,bytesPerRow:17*4,from:MTLRegionMake2D(0,0,17,11),mipmapLevel:0)}
            guard bytes.allSatisfy({$0==expected}) else{throw Failure.mismatch}
        }
        try verify(a,31);try verify(b,201)
        guard let third=queue.makeCommandBuffer() else{throw Failure.command}
        try renderer.encodeUploaded(third,data:blue,layout:layout,target:a,profile:.clean,pooled:true)
        guard renderer.texturePoolStats.hits==1 else{throw Failure.mismatch}
        third.commit();third.waitUntilCompleted();guard third.status == .completed else{throw Failure.command};try verify(a,201)
        renderer.purgeIdleTextures();guard renderer.texturePoolStats.idle==0 else{throw Failure.mismatch}
        print("PASS: D5 RTG pool, overlapping commands, padded uploads, exact pixels and recycling")
    }

    // D4 compares the real shader against the portable sampling reference.
    // Use opaque and varying-alpha synthetic pixels. No private game data.
    static func checkScaleFilters(device:MTLDevice,queue:MTLCommandQueue,renderer:RTGPresenter)throws {
        var tests=0,pixels=0,maxError=0
        for (w,h,tw,th) in [(8,6,24,18),(7,5,21,15),(9,6,3,2),(8,6,4,3),(1,1,7,7)] {
            let layout=RTGSurfaceLayout(width:w,height:h)!
            var bytes=Data(count:layout.byteCount)
            bytes.withUnsafeMutableBytes{(b:UnsafeMutableRawBufferPointer) in
                for y in 0..<h {for x in 0..<w {
                    let i=y*layout.rowBytes+x*4
                    b[i]=UInt8(truncatingIfNeeded:x*73+y*19);b[i+1]=UInt8(truncatingIfNeeded:y*81+x*23);b[i+2]=UInt8(truncatingIfNeeded:(x^y)*59);b[i+3]=UInt8(truncatingIfNeeded:100+x*17+y*13)
                }}
            }
            let source=try renderer.upload(bytes,layout:layout)
            let desc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:tw,height:th,mipmapped:false);desc.storageMode = .shared;desc.usage = .renderTarget
            guard let target=device.makeTexture(descriptor:desc) else{throw Failure.device}
            for f in DisplayScaleFilter.allCases {for soft in [false,true] {for optimized in [false,true] {
                // At exactly 2:1 minification nearest sample centers lie
                // on texel boundaries; do not assert vendor tie-breaking.
                if tw==4 && (f == .nearest || (f == .legacy && !soft)){continue}
                var p=CRTProfile.clean;p.scaleFilter=f;p.softPicture=soft
                let g=layout.viewport(targetWidth:tw,targetHeight:th,profile:p)!,effective=f.effective(sourceWidth:w,sourceHeight:h,viewport:g)
                guard let cmd=queue.makeCommandBuffer() else{throw Failure.command}
                try renderer.encode(cmd,source:source,target:target,profile:p,optimizedSampling:optimized);cmd.commit();cmd.waitUntilCompleted()
                guard cmd.status == .completed else{throw cmd.error ?? Failure.command}
                var out=Data(count:tw*th*4);out.withUnsafeMutableBytes{target.getBytes($0.baseAddress!,bytesPerRow:tw*4,from:MTLRegionMake2D(0,0,tw,th),mipmapLevel:0)}
                for y in 0..<th {for x in 0..<tw {
                    let uv=SIMD2((Double(x)+0.5-g.x)/g.width,(Double(y)+0.5-g.y)/g.height)
                    let value=effective.reference(uv:uv,width:w,height:h,softPicture:soft){a,b in
                        let i=b*layout.rowBytes+a*4
                        return SIMD4(Double(bytes[i]),Double(bytes[i+1]),Double(bytes[i+2]),Double(bytes[i+3]))/255
                    }!
                    let i=(y*tw+x)*4
                    for k in 0..<4 {
                        let actual=Int(out[i+(k==3 ? 3:2-k)]),expected=Int((value[k]*255).rounded())
                        let error=abs(actual-expected);maxError=max(error,maxError)
                        // Hardware linear interpolation is implementation-dependent;
                        // allow at most two quantization levels per channel.
                        if error>2 {print("D4 mismatch mode=\(f.key) effective=\(effective.key) size=\(w)x\(h)->\(tw)x\(th) pixel=\(x),\(y) channel=\(k) actual=\(actual) expected=\(expected)");throw Failure.mismatch}
                    };pixels+=1
                }};tests+=1
            }}}
        }
        print("PASS: \(tests) D4/D6 GPU filter cases, \(pixels) pixels, maximum channel error \(maxError)")
    }
    static func checkGlow(device:MTLDevice,queue:MTLCommandQueue,renderer:RTGPresenter)throws {
        let w=7,h=5,l=RTGSurfaceLayout(width:w,height:h)!
        var bytes=Data(count:l.byteCount)
        for y in 0..<h{for x in 0..<w{let i=(y*w+x)*4;bytes[i]=UInt8(truncatingIfNeeded:x*69+y*19);bytes[i+1]=UInt8(truncatingIfNeeded:y*83);bytes[i+2]=UInt8(truncatingIfNeeded:x*31);bytes[i+3]=117}}
        let source=try renderer.upload(bytes,layout:l)
        let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:w,height:h,mipmapped:false);d.storageMode = .shared;d.usage = .renderTarget
        guard let target=device.makeTexture(descriptor:d) else{throw Failure.device}
        func pixel(_ x:Int,_ y:Int)->SIMD4<Double>{let i=(min(h-1,max(0,y))*w+min(w-1,max(0,x)))*4;return SIMD4(Double(bytes[i]),Double(bytes[i+1]),Double(bytes[i+2]),Double(bytes[i+3]))/255}
        for strength in [0.0,0.25,0.5,1.0] {
            var p=CRTProfile.clean;p.phosphorGlow=strength
            guard let cmd=queue.makeCommandBuffer() else{throw Failure.command}
            try renderer.encode(cmd,source:source,target:target,profile:p);cmd.commit();cmd.waitUntilCompleted()
            guard cmd.status == .completed else{throw Failure.command}
            var out=Data(count:l.byteCount);out.withUnsafeMutableBytes{target.getBytes($0.baseAddress!,bytesPerRow:w*4,from:MTLRegionMake2D(0,0,w,h),mipmapLevel:0)}
            for y in 0..<h{for x in 0..<w{
                let neighbors=[pixel(x-1,y),pixel(x+1,y),pixel(x,y-1),pixel(x,y+1)].map{SIMD3($0.x,$0.y,$0.z)}
                let expected=DisplayPhosphorGlow.reference(pixel(x,y),neighbors:neighbors,strength:strength),i=(y*w+x)*4
                for k in 0..<4{guard abs(Int(out[i+(k==3 ? 3:2-k)])-Int((expected[k]*255).rounded()))<=2 else{throw Failure.mismatch}}
            }}
        }
        print("PASS: D6 SDR glow, 140 pixels, alpha, clamp and zero-strength bypass")
    }
}
