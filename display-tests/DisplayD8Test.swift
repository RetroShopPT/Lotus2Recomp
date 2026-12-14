import Foundation
import Metal

@main struct DisplayD8Test {
    static func main()throws {
        guard let d=MTLCreateSystemDefaultDevice(),let q=d.makeCommandQueue() else{throw DisplayD7Error.pipeline}
        let post=try DisplayD7Postprocess(device:d)
        func texture(_ w:Int,_ h:Int,_ f:MTLPixelFormat,_ usage:MTLTextureUsage,_ storage:MTLStorageMode = .shared)throws->MTLTexture{
            let desc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:f,width:w,height:h,mipmapped:false)
            desc.usage=usage;desc.storageMode=storage
            guard let t=d.makeTexture(descriptor:desc) else{throw DisplayD7Error.texture};return t
        }
        func pass(_ out:MTLTexture)->MTLRenderPassDescriptor{
            let p=MTLRenderPassDescriptor();p.colorAttachments[0].texture=out
            p.colorAttachments[0].loadAction = .dontCare;p.colorAttachments[0].storeAction = .store;return p
        }
        func complete(_ cmd:MTLCommandBuffer)throws->Double{
            let done=DispatchSemaphore(value:0);cmd.addCompletedHandler{_ in done.signal()}
            cmd.commit();cmd.waitUntilCompleted()
            guard done.wait(timeout:.now()+5) == .success,cmd.status == .completed else{throw DisplayD7Error.command}
            return (cmd.gpuEndTime-cmd.gpuStartTime)*1000
        }
        // Independent, synchronous budget and lease tests with real Metal surfaces.
        let key=DisplayD8ScratchKey(width:32,height:24,bloom:true,half:true)
        let pool=DisplayD8ScratchPool(budget:key.bytes*2)
        func make()->DisplayD8Scratch?{
            guard let s=try? texture(32,24,.bgra8Unorm,[.shaderRead,.renderTarget]) else{return nil}
            return DisplayD8Scratch(source:s,temporary:nil,bright:nil)
        }
        let a=try pool.take(key:key,reuse:true,make:make)
        let b=try pool.take(key:key,reuse:true,make:make)
        precondition(a.scratch.source !== b.scratch.source)
        do{_=try pool.take(key:key,reuse:true,make:make);preconditionFailure("over budget")}catch DisplayD7Error.texture{}
        a.finish();a.finish()
        let c=try pool.take(key:key,reuse:true,make:make)
        precondition(c.scratch.source === a.scratch.source)
        b.finish();c.finish()
        precondition(pool.summary.contains("active 0 idle 2") && pool.summary.contains("hits 1 alloc 2 refused 1"))
        let n=try pool.take(key:key,reuse:false,make:make);n.finish()
        precondition(pool.summary.contains("active 0 idle 0 bytes 0"))
        // Actual command-buffer leases. Two overlapping commands must not alias;
        // after completion, a third command can reuse either surface.
        let x=q.makeCommandBuffer()!,y=q.makeCommandBuffer()!
        let sx=try post.borrow(width:32,height:24,bloom:true,half:true,reuse:true,command:x)
        let sy=try post.borrow(width:32,height:24,bloom:true,half:true,reuse:true,command:y)
        precondition(sx.source !== sy.source && sx.temporary! !== sy.temporary!)
        _=try complete(x);_=try complete(y)
        let z=q.makeCommandBuffer()!
        let sz=try post.borrow(width:32,height:24,bloom:true,half:true,reuse:true,command:z)
        precondition(sz.source === sx.source || sz.source === sy.source)
        _=try complete(z)
        print("PASS: D8 scratch overlap isolation, exact reuse, completion pin, double finish, budget refusal, no-reuse drain")
        // The newest returned allocation must remain reusable even with
        // four stale idle keys. This guards the old cache starvation bug.
        let lru=DisplayD8ScratchPool(budget:1024*1024)
        for width in 1...5{
            let k=DisplayD8ScratchKey(width:width,height:1,bloom:false,half:false)
            let t=try lru.take(key:k,reuse:true,make:make);t.finish()
        }
        let newest=DisplayD8ScratchKey(width:5,height:1,bloom:false,half:false)
        let reused=try lru.take(key:newest,reuse:true,make:make);reused.finish()
        precondition(lru.summary.contains("active 0 idle 4") && lru.summary.contains("hits 1 alloc 5"))
        let mask=try DisplayD8MaskFile.parse("# generated fixture\n2,1\n4,1\nResolution=1080\nv2\n2,2\n70f,00c\n4fa,105")
        precondition(mask.variants.count==2)
        precondition(mask.variant(forHeight:1079)?.cells==[0x42a,0x12a])
        precondition(mask.variant(forHeight:1080)?.cells==[0x70f,0x00c,0x4fa,0x105])
        precondition(DisplayD8MaskVariant.color(0x4fa)==SIMD4<Float16>(1.9375,0.625,0.625,1))
        precondition(DisplayD8MaskVariant.color(0x00c)==SIMD4<Float16>(0.75,0.75,0.75,1))
        let variant=mask.variants[1],rot=try variant.texture(device:d,rotated:true)
        var pixels=[SIMD4<Float16>](repeating:.zero,count:4)
        pixels.withUnsafeMutableBytes{rot.getBytes($0.baseAddress!,bytesPerRow:16,from:MTLRegionMake2D(0,0,2,2),mipmapLevel:0)}
        precondition(pixels==[0x4fa,0x70f,0x105,0x00c].map{DisplayD8MaskVariant.color(UInt16($0))})
        for malformed in ["","17,1\n1","v2\n1,2\n701","v2\n1,1\n8ff","v2\n1,1\n-1","1,1\n1\nResolution=0\n1,1\n2","v2\n1,1\n4ff,123"]{
            do{_=try DisplayD8MaskFile.parse(malformed);preconditionFailure("invalid mask accepted")}
            catch is DisplayD8MaskError{}
        }
        print("PASS: MiSTer v1/v2 parser, height variants, color gains, rotation Metal readback, strict invalid input and LRU")
        if let folder=ProcessInfo.processInfo.environment["DISPLAY_D8_MASK_TEST_DIR"]{
            let url=URL(fileURLWithPath:folder,isDirectory:true)
            let files=try FileManager.default.contentsOfDirectory(at:url,includingPropertiesForKeys:nil)
                .filter{$0.pathExtension.lowercased()=="txt"}
            guard !files.isEmpty else{throw DisplayD8MaskError.syntax}
            var count=0
            for file in files{
                let parsed=try DisplayD8MaskFile.load(url:file)
                for v in parsed.variants{_=try v.texture(device:d,rotated:false);_=try v.texture(device:d,rotated:true);count+=1}
            }
            print("PASS: local MiSTer collection \(files.count) files, \(count) variants loaded into Metal; no assets copied")
        }
        let weights=[0.0625,0.25,0.375,0.25,0.0625]
        func linear(_ a:Double)->Double{a<=0.04045 ? a/12.92:pow((a+0.055)/1.055,2.4)}
        func srgb(_ a:Double)->Double{let c=max(0,min(1,a));return c<=0.0031308 ? c*12.92:1.055*pow(c,1/2.4)-0.055}
        var checked=0,maxSDR=0,maxEDR=0.0,aboveOne=0
        for (w,h) in [(31,23),(32,24),(1,1)]{
            let l=w>1 ? 3:0,t=h>1 ? 2:0,r=w>1 ? w-2:w,b=h>1 ? h-3:h
            let v=SIMD4<Float>(Float(l),Float(t),Float(r-l),Float(b-t))
            func inside(_ x:Int,_ y:Int)->Bool{x>=l&&x<r&&y>=t&&y<b}
            var data=[UInt8](repeating:0,count:w*h*4)
            for y in 0..<h{for x in 0..<w{
                let i=(y*w+x)*4
                if inside(x,y){data[i]=UInt8((x*23+y*17+201)%256);data[i+1]=UInt8((x*7+y*13+127)%256);data[i+2]=UInt8((x*31+y*3+255)%256)}
                data[i+3]=UInt8(50+(x+y)%200)
            }}
            let src=try texture(w,h,.bgra8Unorm,.shaderRead)
            data.withUnsafeBytes{src.replace(region:MTLRegionMake2D(0,0,w,h),mipmapLevel:0,withBytes:$0.baseAddress!,bytesPerRow:w*4)}
            let bw=(w+1)/2,bh=(h+1)/2
            func bright(_ x:Int,_ y:Int,_ c:Int)->Double{
                guard x>=0,x<bw,y>=0,y<bh else{return 0}
                var sum=0.0
                for yy in 0...1{for xx in 0...1{
                    let u=x*2+xx,v=y*2+yy
                    if inside(u,v){sum+=max(0,linear(Double(data[(v*w+u)*4+c])/255)-0.4)}
                }}
                return Double(Float16(sum*0.25))
            }
            func horizontal(_ x:Int,_ y:Int,_ c:Int,_ radius:Int)->Double{
                guard x>=0,x<bw,y>=0,y<bh else{return 0}
                var sum=0.0
                for i in -2...2{sum+=weights[i+2]*bright(x+i*radius,y,c)}
                return Double(Float16(sum))
            }
            func sample(_ u:Double,_ v:Double,_ c:Int,_ radius:Int)->Double{
                let x=Int(floor(u-0.5)),y=Int(floor(v-0.5)),fx=u-0.5-Double(x),fy=v-0.5-Double(y)
                let a=horizontal(x,y,c,radius)*(1-fx)+horizontal(x+1,y,c,radius)*fx
                let b=horizontal(x,y+1,c,radius)*(1-fx)+horizontal(x+1,y+1,c,radius)*fx
                return a*(1-fy)+b*fy
            }
            for radius in 1...4{for head:Float in [1,2.5]{
                let useEDR=head>1
                let cfg=DisplayD7Settings(edrRequested:useEDR,bloom:0.7,radius:radius,halfBloom:true,reuseScratch:true)
                let out=try texture(w,h,useEDR ? .rgba16Float:.bgra8Unorm,.renderTarget)
                let cmd=q.makeCommandBuffer()!
                let s=try post.borrow(width:w,height:h,bloom:true,half:true,reuse:true,command:cmd)
                try post.encode(cmd,source:src,temporary:s.temporary,bright:s.bright,output:pass(out),viewport:v,settings:cfg,headroom:head)
                _=try complete(cmd)
                var out8=[UInt8](repeating:0,count:data.count),out16=[UInt16](repeating:0,count:data.count)
                if useEDR{out16.withUnsafeMutableBytes{out.getBytes($0.baseAddress!,bytesPerRow:w*8,from:MTLRegionMake2D(0,0,w,h),mipmapLevel:0)}}
                else{out8.withUnsafeMutableBytes{out.getBytes($0.baseAddress!,bytesPerRow:w*4,from:MTLRegionMake2D(0,0,w,h),mipmapLevel:0)}}
                for y in 0..<h{for x in 0..<w{
                    let base=(y*w+x)*4
                    var rgb=[Double]()
                    let rad=max(1,(radius+1)/2)
                    for c in 0..<3{
                        var value=linear(Double(data[base+c])/255)
                        if inside(x,y){
                            var halo=0.0
                            for j in -2...2{
                                halo+=weights[j+2]*sample((Double(x)+0.5)*0.5,(Double(y)+0.5)*0.5+Double(j*rad),c,rad)
                            }
                            value+=Double(cfg.bloom)*halo
                        }
                        rgb.append(value)
                    }
                    if useEDR{
                        let p=max(0,min(1,((rgb.max() ?? 0)-0.65)/0.35))
                        let gain=inside(x,y) ? 1+(Double(head)-1)*0.5*p*p*(3-2*p):1
                        for c in 0..<3{
                            let expected=min(Double(head),rgb[c]*gain),value=Double(Float16(bitPattern:out16[base+2-c]))
                            let err=abs(expected-value);maxEDR=max(maxEDR,err)
                            precondition(err<0.006 && value>=0 && value<=Double(head));if value>1{aboveOne+=1}
                        }
                        precondition(abs(Double(Float16(bitPattern:out16[base+3]))-Double(data[base+3])/255)<0.001)
                    }else{
                        for c in 0..<3{
                            let err=abs(Int((srgb(rgb[c])*255).rounded())-Int(out8[base+c]));maxSDR=max(maxSDR,err);precondition(err<=2)
                        }
                        precondition(out8[base+3]==data[base+3])
                    }
                    checked+=3
                }}
            }}
        }
        precondition(aboveOne>0)
        print("PASS: D8 half bloom \(checked) channel comparisons, odd/1px dimensions, SDR error \(maxSDR), EDR error \(maxEDR), extended values \(aboveOne), alpha and borders")
        for (w,h) in [(960,600),(1920,1200),(2560,1440)]{
            let src=try texture(w,h,.bgra8Unorm,.shaderRead)
            let data=[UInt8](repeating:220,count:w*h*4)
            data.withUnsafeBytes{src.replace(region:MTLRegionMake2D(0,0,w,h),mipmapLevel:0,withBytes:$0.baseAddress!,bytesPerRow:w*4)}
            let out=try texture(w,h,.rgba16Float,.renderTarget,.private)
            let v=SIMD4<Float>(0,0,Float(w),Float(h))
            var times=[[Double](),[Double]()]
            for i in 0..<18{
                for path in (i%2==0 ? [0,1]:[1,0]){
                    let cmd=q.makeCommandBuffer()!,half=path==1
                    let cfg=DisplayD7Settings(edrRequested:true,bloom:0.6,halfBloom:half,reuseScratch:true)
                    let s=try post.borrow(width:w,height:h,bloom:true,half:half,reuse:true,command:cmd)
                    try post.encode(cmd,source:src,temporary:s.temporary,bright:s.bright,output:pass(out),viewport:v,settings:cfg,headroom:2)
                    let ms=try complete(cmd);if i>=3&&ms.isFinite&&ms>0{times[path].append(ms)}
                }
            }
            for path in 0...1{
                let a=times[path].sorted();precondition(a.count==15)
                let key=DisplayD8ScratchKey(width:w,height:h,bloom:true,half:path==1)
                print("D8_BLOOM_BENCH \(w)x\(h) \(path==0 ? "full":"half") median_ms=\(String(format:"%.4f",a[7])) p90_ms=\(String(format:"%.4f",a[13])) scratch_bytes=\(key.bytes)")
            }
        }
        print("D8 \(post.poolSummary)")
    }
}

