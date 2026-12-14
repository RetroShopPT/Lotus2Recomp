import Foundation
import Metal

@main struct DisplayD7Test {
    static func main()throws {
        var clock=DisplayD7Pacing()
        clock.reset(fps:120)
        let token=clock.generation
        for i in 0...480{clock.record(time:10+Double(i)/120,token:token)}
        precondition(clock.intervalCount==480 && clock.late==0 && clock.dropped==0)
        precondition(abs(clock.percentile(0.95)!-1000/120)<0.00001)
        clock.record(time:0,token:token);clock.record(time:.nan,token:token)
        clock.record(time:11,token:token);clock.record(time:14.025,token:token)
        precondition(clock.dropped==1 && clock.invalid==2 && clock.late==1)
        precondition(clock.summary.contains("no timestamp 1") && clock.summary.contains("invalid 2"))
        clock.reset(fps:60);clock.record(time:15,token:token)
        precondition(clock.intervalCount==0 && clock.percentile(0.95)==nil)
        for h in [Double.nan,-1,0,1,1.5,2,4,50] {
            let e=DisplayD7Settings.headroom(requested:true,available:h)
            precondition(e>=1 && e<=4)
            precondition(DisplayD7Settings.headroom(requested:false,available:h)==1)
        }
        print("PASS: 480 synthetic 120 Hz intervals, explicit drops, stale/invalid timestamps, late gaps, reset, EDR fallback")
        guard let d=MTLCreateSystemDefaultDevice(),let q=d.makeCommandQueue() else{throw DisplayD7Error.pipeline}
        let post=try DisplayD7Postprocess(device:d)
        let w=32,h=24,v=SIMD4<Float>(4,3,24,18)
        let weights:[Double]=[0.0625,0.25,0.375,0.25,0.0625]
        func inside(_ x:Int,_ y:Int)->Bool{x>=4&&x<28&&y>=3&&y<21}
        func linear(_ x:Double)->Double{x<=0.04045 ? x/12.92:pow((x+0.055)/1.055,2.4)}
        func encoded(_ x:Double)->Double{let c=max(0,min(1,x));return c<=0.0031308 ? c*12.92:1.055*pow(c,1/2.4)-0.055}
        var bytes=[UInt8](repeating:0,count:w*h*4)
        for y in 0..<h{for x in 0..<w{
            let i=(y*w+x)*4
            if inside(x,y){
                bytes[i]=UInt8((x*13+y*3)%256)
                bytes[i+1]=UInt8((x*9+y*17)%256)
                bytes[i+2]=UInt8((x*23+y*11)%256)
            }
            bytes[i+3]=UInt8(50+(x+y)%200)
        }}
        func texture(_ width:Int,_ height:Int,_ format:MTLPixelFormat,_ usage:MTLTextureUsage,_ shared:Bool=true)throws->MTLTexture{
            let t=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:format,width:width,height:height,mipmapped:false)
            t.usage=usage;t.storageMode=shared ? .shared:.private
            guard let tex=d.makeTexture(descriptor:t) else{throw DisplayD7Error.texture};return tex
        }
        let source=try texture(w,h,.bgra8Unorm,.shaderRead)
        bytes.withUnsafeBytes{source.replace(region:MTLRegionMake2D(0,0,w,h),mipmapLevel:0,withBytes:$0.baseAddress!,bytesPerRow:w*4)}
        let (_,temp)=try post.scratch(width:w,height:h,bloom:true)
        func render(_ source:MTLTexture,_ temp:MTLTexture?,_ target:MTLTexture,_ viewport:SIMD4<Float>,_ cfg:DisplayD7Settings,_ head:Float)throws->Double{
            let pass=MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture=target
            pass.colorAttachments[0].loadAction = .dontCare;pass.colorAttachments[0].storeAction = .store
            guard let cmd=q.makeCommandBuffer() else{throw DisplayD7Error.command}
            try post.encode(cmd,source:source,temporary:temp,output:pass,viewport:viewport,settings:cfg,headroom:head)
            cmd.commit();cmd.waitUntilCompleted()
            if cmd.status != .completed{print(String(describing:cmd.error));throw DisplayD7Error.command}
            return (cmd.gpuEndTime-cmd.gpuStartTime)*1000
        }
        func reference(_ x:Int,_ y:Int,_ c:Int,_ strength:Double,_ radius:Int,_ head:Double,_ edr:Bool)->Double {
            func l(_ xx:Int,_ yy:Int,_ cc:Int)->Double {
                guard xx>=0,xx<w,yy>=0,yy<h else{return 0}
                return linear(Double(bytes[(yy*w+xx)*4+cc])/255)
            }
            func sample(_ cc:Int)->Double{
                var a=l(x,y,cc)
                if inside(x,y)&&strength>0{
                    var halo=0.0
                    for j in -2...2{for i in -2...2{
                        let xx=x+i*radius,yy=y+j*radius
                        if inside(xx,yy){halo+=weights[i+2]*weights[j+2]*max(0,l(xx,yy,cc)-0.4)}
                    }}
                    a+=strength*halo
                }
                return a
            }
            let a=sample(c)
            if !edr{return encoded(a)}
            let peak=max(sample(0),max(sample(1),sample(2)))
            let t=max(0,min(1,(peak-0.65)/0.35))
            return min(head,max(0,a*(inside(x,y) ? 1+(head-1)*0.5*t*t*(3-2*t):1)))
        }
        var maxSDR=0,maxEDR=0.0,aboveOne=0,checked=0
        for strength:Float in [0,0.4,1]{for radius in [1,2,4] {
            let cfg=DisplayD7Settings(edrRequested:false,bloom:strength,pacing:false,motion:false,radius:radius)
            let out=try texture(w,h,.bgra8Unorm,.renderTarget)
            _=try render(source,temp,out,v,cfg,1)
            var result=[UInt8](repeating:0,count:bytes.count)
            result.withUnsafeMutableBytes{out.getBytes($0.baseAddress!,bytesPerRow:w*4,from:MTLRegionMake2D(0,0,w,h),mipmapLevel:0)}
            if strength==0{precondition(result==bytes)}
            for y in 0..<h{for x in 0..<w{
                let base=(y*w+x)*4
                precondition(result[base+3]==bytes[base+3])
                for c in 0..<3 {
                    let expected=Int((reference(x,y,c,Double(strength),radius,1,false)*255).rounded())
                    let err=abs(Int(result[base+c])-expected);maxSDR=max(maxSDR,err)
                    precondition(err<=2);checked+=1
                }
            }}
            for head:Float in [1,2,4] {
                let out=try texture(w,h,.rgba16Float,.renderTarget)
                _=try render(source,temp,out,v,cfg,head)
                var result=[UInt16](repeating:0,count:bytes.count)
                result.withUnsafeMutableBytes{out.getBytes($0.baseAddress!,bytesPerRow:w*8,from:MTLRegionMake2D(0,0,w,h),mipmapLevel:0)}
                for y in 0..<h{for x in 0..<w{
                    let base=(y*w+x)*4
                    let a=Double(Float16(bitPattern:result[base+3]))
                    precondition(abs(a-Double(bytes[base+3])/255)<0.001)
                    for c in 0..<3{
                        let value=Double(Float16(bitPattern:result[base+2-c]))
                        let expected=reference(x,y,c,Double(strength),radius,Double(head),true)
                        let err=abs(value-expected);maxEDR=max(maxEDR,err)
                        precondition(err<0.005 && value>=0 && value<=Double(head))
                        if value>1{aboveOne+=1};checked+=1
                    }
                }}
            }
        }}
        precondition(aboveOne>0)
        do{_=try post.scratch(width:8192,height:8192,bloom:true);preconditionFailure("oversized scratch accepted")}catch DisplayD7Error.texture{}
        print("PASS: D7 Metal \(checked) channel comparisons, SDR error \(maxSDR), EDR error \(maxEDR), \(aboveOne) extended values, alpha and viewport preserved")
        // Benchmarks use offscreen resources, not scanout. Each pair is
        // evaluated under the same viewport/size. No persistent auto-selection.
        for (ww,hh) in [(960,600),(1920,1200)] {
            let src=try texture(ww,hh,.bgra8Unorm,.shaderRead)
            let b=[UInt8](repeating:220,count:ww*hh*4)
            b.withUnsafeBytes{src.replace(region:MTLRegionMake2D(0,0,ww,hh),mipmapLevel:0,withBytes:$0.baseAddress!,bytesPerRow:ww*4)}
            let (_,scratch)=try post.scratch(width:ww,height:hh,bloom:true)
            let viewport=SIMD4<Float>(0,0,Float(ww),Float(hh))
            let outSDR=try texture(ww,hh,.bgra8Unorm,.renderTarget,false)
            let outEDR=try texture(ww,hh,.rgba16Float,.renderTarget,false)
            for (name,target,cfg,head) in [
                ("sdr-copy",outSDR,DisplayD7Settings(),Float(1)),
                ("sdr-bloom",outSDR,DisplayD7Settings(bloom:0.6),Float(1)),
                ("edr",outEDR,DisplayD7Settings(edrRequested:true),Float(2)),
                ("edr-bloom",outEDR,DisplayD7Settings(edrRequested:true,bloom:0.6),Float(2))]{
                var times=[Double]()
                for i in 0..<18{
                    let ms=try render(src,scratch,target,viewport,cfg,head)
                    if i>=3 && ms.isFinite && ms>0{times.append(ms)}
                }
                guard times.count==15 else{throw DisplayD7Error.command}
                times.sort()
                print("D7_POST_BENCH \(ww)x\(hh) \(name) median_ms=\(String(format:"%.4f",times[7])) p90_ms=\(String(format:"%.4f",times[13]))")
            }
        }
        print("PASS: eight postprocess benchmarks; GPU only, not live pacing or complete frame")
    }
}

