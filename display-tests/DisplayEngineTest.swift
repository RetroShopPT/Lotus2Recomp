import Foundation

@main struct DisplayEngineTest {
    static func main() throws {
        try checkDisplayScaleFilters()
        try checkDisplayPool()
        try checkDisplayD6()
        var geometryCases=0
        // Physical drawable sizes, many odd boundaries and non-320 sources.
        for sw in [160,256,320,640,1280] {for sh in [144,200,256,480,720] {
            for w in stride(from:1,through:4096,by:67){for h in stride(from:1,through:2160,by:53){
                for aspect in [false,true] {for integer in [false,true] {
                    let g=DisplayViewport.fit(width:w,height:h,sourceWidth:sw,sourceHeight:sh,aspect43:aspect,integer:integer)!
                    precondition(g.x>=(-1e-8) && g.y>=(-1e-8) && g.width>0 && g.height>0)
                    precondition(g.x+g.width<=Double(w)+1e-8 && g.y+g.height<=Double(h)+1e-8)
                    let a=aspect ? 4.0/3.0:Double(sw)/Double(sh)
                    if let n=g.integerRows{
                        precondition(integer && n>=1 && g.height==Double(sh*n))
                        precondition(g.x==floor(g.x) && g.y==floor(g.y))
                        precondition(aspect ? abs(g.width-g.height*a)<1.001 : g.width==Double(sw*n))
                        precondition(Double((n+1)*sh)>Double(h) || (aspect ? floor(Double((n+1)*sh)*a):Double((n+1)*sw))>Double(w))
                    }else{
                        let vw=min(Double(w),Double(h)*a),vh=vw/a
                        precondition(g.width==vw && g.height==vh && g.x==(Double(w)-vw)/2 && g.y==(Double(h)-vh)/2)
                    }
                    geometryCases+=1
                }}
            }}
        }}
        precondition(DisplayViewport.fit(width:0,height:480,sourceWidth:320,sourceHeight:200,aspect43:false,integer:true)==nil)
        precondition(DisplayViewport.fit(width:Int.max,height:480,sourceWidth:320,sourceHeight:200,aspect43:false,integer:true)==nil)
        precondition(DisplayViewport.fit(width:1000,height:700,sourceWidth:320,sourceHeight:200,aspect43:false,integer:true)==DisplayViewport(x:20,y:50,width:960,height:600,integerRows:3))
        print("PASS: \(geometryCases) viewport cases, exact legacy geometry and integer fit/fallback")
        let values:[Double]=[0,0.5,0.75,1,1.25,1.5,2,.infinity,.nan]
        var tones=0
        for g in values{for c in values{for s in values{for a in values{
            var t=DisplayTone(gain:g,contrast:c,saturation:s,gamma:a);t.normalize()
            let p=t.shaderParameters
            precondition((0.5...1.5).contains(p.x) && (0.5...1.5).contains(p.y) && (0...2).contains(p.z) && (0.5...2).contains(p.w))
            for x in stride(from:0,through:255,by:17){
                let rgb=SIMD3<Float>(Float(x)/255,Float(255-x)/255,Float(x%101)/100)
                let out=t.reference(rgb);precondition(out.x.isFinite && out.y.isFinite && out.z.isFinite && (0...1).contains(out.x) && (0...1).contains(out.y) && (0...1).contains(out.z))
                precondition(DisplayTone.neutral.reference(rgb)==rgb)
                tones+=1
            }
        }}}}
        var desaturated=DisplayTone.neutral;desaturated.saturation=0
        let y=desaturated.reference(SIMD3<Float>(1,0,0));precondition(abs(y.x-0.2126)<0.00001 && y.x==y.y && y.y==y.z)
        print("PASS: \(tones) SDR reference colors, finite ranges, neutral identity and luminance")
        var history=DisplayTextureHistory(),stats=DisplayEngineCounters()
        let a=Data(repeating:0x55,count:320*200*4);var b=a;b[b.count-1]=0x54
        for i in 0..<1000 {
            let data=i%7==0 ? b:a,enabled=i%13 != 0
            let expected=enabled && i>0 && (i-1)%13 != 0 && ((i%7==0)==((i-1)%7==0))
            let reuse=history.canReuse(data,enabled:enabled);precondition(reuse==expected)
            history.publish(data,enabled:enabled);stats.upload(bytes:data.count,reused:reuse)
        }
        precondition(stats.allocations+stats.reused==1000 && stats.uploadedBytes==stats.allocations*UInt64(a.count))
        history.reset();precondition(!history.canReuse(a,enabled:true));stats.queueFull();precondition(stats.backpressure==1)
        print("PASS: 1000 exact repeat decisions incl. single-byte differences, enable/disable, byte counters and reset")
        var config=AmigaGameConfiguration();config.aspect43=true;config.volume=0.25
        let old=try JSONEncoder().encode(config)
        let restored=try JSONDecoder().decode(AmigaGameConfiguration.self,from:old)
        precondition(restored.displayEngine==nil && restored.displayOptions == .standard)
        var v=DisplayEngineOptions.standard;v.integerScaling=true;v.exactTextureReuse=true;v.queueDepth=1;v.telemetry=true;v.tone.gain=1.2;v.tone.gamma=1.8
        config.displayEngine=v
        let decoded=try JSONDecoder().decode(AmigaGameConfiguration.self,from:JSONEncoder().encode(config))
        precondition(decoded==config && decoded.displayOptions==v)
        config.displayEngine?.queueDepth=Int.max;config.displayEngine?.tone.gain = .nan;config.normalize()
        precondition(config.displayOptions.queueDepth==2 && config.displayOptions.tone.gain==1 && config.aspect43 && config.volume==0.25)
        var json=try JSONSerialization.jsonObject(with:old) as! [String:Any]
        json["displayEngine"]=["integerScaling":true,"queueDepth":"bad","tone":["gain":1.25,"gamma":"bad"]] as [String:Any]
        let partial=try JSONDecoder().decode(AmigaGameConfiguration.self,from:JSONSerialization.data(withJSONObject:json))
        precondition(partial.aspect43 && partial.volume==0.25 && partial.displayOptions.integerScaling && partial.displayOptions.queueDepth==2 && partial.displayOptions.tone.gain==1.25 && partial.displayOptions.tone.gamma==1)
        json["displayEngine"]="bad"
        let invalid=try JSONDecoder().decode(AmigaGameConfiguration.self,from:JSONSerialization.data(withJSONObject:json))
        precondition(invalid.aspect43 && invalid.volume==0.25 && invalid.displayOptions == .standard)
        var d7=try JSONDecoder().decode(DisplayEngineOptions.self,from:Data(#"{"texturePool":true}"#.utf8))
        precondition(d7.texturePool && !d7.d7EDR && d7.d7Bloom==0 && d7.d7Radius==2 && !d7.d7Motion && !d7.d7Pacing)
        d7.d7EDR=true;d7.d7Bloom=0.6;d7.d7Radius=4;d7.d7Motion=true;d7.d7Pacing=true
        let savedD7=try JSONDecoder().decode(DisplayEngineOptions.self,from:JSONEncoder().encode(d7));precondition(savedD7==d7)
        let invalidD7=try JSONDecoder().decode(DisplayEngineOptions.self,from:Data(#"{"d7EDR":"bad","d7Bloom":9,"d7Radius":-2,"d7Motion":7,"d7Pacing":true,"texturePool":true}"#.utf8))
        precondition(!invalidD7.d7EDR && invalidD7.d7Bloom==1 && invalidD7.d7Radius==1 && !invalidD7.d7Motion && invalidD7.d7Pacing && invalidD7.texturePool)
        var c7=AmigaGameConfiguration();c7.displayEngine=d7;CRTProfile.clean.apply(to:&c7)
        precondition(c7.displayOptions.d7EDR && c7.displayOptions.d7Bloom==0.6 && c7.displayOptions.d7Radius==4 && c7.displayOptions.d7Motion && c7.displayOptions.d7Pacing)
        precondition(!d7.d8HalfBloom && !d7.d8ReuseScratch)
        d7.d8HalfBloom=true;d7.d8ReuseScratch=true
        let savedD8=try JSONDecoder().decode(DisplayEngineOptions.self,from:JSONEncoder().encode(d7));precondition(savedD8==d7)
        let badD8=try JSONDecoder().decode(DisplayEngineOptions.self,from:Data(#"{"d8HalfBloom":7,"d8ReuseScratch":true,"d7Motion":true}"#.utf8))
        precondition(!badD8.d8HalfBloom && badD8.d8ReuseScratch && badD8.d7Motion)
        c7.displayEngine=d7;CRTProfile.clean.apply(to:&c7)
        precondition(c7.displayOptions.d8HalfBloom && c7.displayOptions.d8ReuseScratch)
        precondition(!d7.d9AdaptiveBloom)
        d7.d9AdaptiveBloom=true
        let savedD9=try JSONDecoder().decode(DisplayEngineOptions.self,from:JSONEncoder().encode(d7));precondition(savedD9==d7)
        let badD9=try JSONDecoder().decode(DisplayEngineOptions.self,from:Data(#"{"d9AdaptiveBloom":"bad","d8HalfBloom":true}"#.utf8))
        precondition(!badD9.d9AdaptiveBloom && badD9.d8HalfBloom)
        c7.displayEngine=d7;CRTProfile.clean.apply(to:&c7)
        precondition(c7.displayOptions.d9AdaptiveBloom)
        precondition(!d7.d10RealtimeProtection)
        d7.d10RealtimeProtection=true
        let savedD10=try JSONDecoder().decode(DisplayEngineOptions.self,from:JSONEncoder().encode(d7));precondition(savedD10==d7)
        let badD10=try JSONDecoder().decode(DisplayEngineOptions.self,from:Data(#"{"d10RealtimeProtection":"bad","d9AdaptiveBloom":true}"#.utf8))
        precondition(!badD10.d10RealtimeProtection && badD10.d9AdaptiveBloom)
        c7.displayEngine=d7;CRTProfile.clean.apply(to:&c7)
        precondition(c7.displayOptions.d10RealtimeProtection)
        precondition(!d7.d12DirectEDR)
        d7.d12DirectEDR=true
        let savedD12=try JSONDecoder().decode(DisplayEngineOptions.self,from:JSONEncoder().encode(d7));precondition(savedD12==d7)
        let badD12=try JSONDecoder().decode(DisplayEngineOptions.self,from:Data(#"{"d12DirectEDR":"bad","d10RealtimeProtection":true}"#.utf8))
        precondition(!badD12.d12DirectEDR && badD12.d10RealtimeProtection)
        c7.displayEngine=d7;CRTProfile.clean.apply(to:&c7)
        precondition(c7.displayOptions.d12DirectEDR)
        print("PASS: D7–D12 saved preferences, migration, malformed fields, bounds and CRT-profile isolation")
        print("PASS: legacy preference migration, complete round-trip, isolated normalization and malformed enhancement recovery")
        for mode in CRTMask.allCases {
            let tile=mode.tileRGBA
            precondition(tile.count==24*24*4 && mode.average>=0 && mode.average<=1 && !mode.name.isEmpty && !mode.key.isEmpty && !mode.detail.isEmpty)
            let sums=(0..<3).map{k in stride(from:k,to:tile.count,by:4).reduce(0){$0+Int(tile[$1])}}
            precondition(sums[0]==sums[1] && sums[1]==sums[2])
            precondition(stride(from:3,to:tile.count,by:4).allSatisfy{tile[$0]==255})
        }
        precondition(Set(CRTMask.allCases.map{$0.key}).count==18)
        print("PASS: 18 mask tiles, 10368 RGBA texels, neutral RGB averages, stable IDs")
        var tests=0
        for start:UInt64 in [0,1,1<<53,UInt64.max-10] {
            for interval in [0.020,1/60.0,1/120.0] {
                var t=AmigaPresentationTimeline(interval:interval)
                for n in 0...5 {t.push(start+UInt64(n),now:Double(n)*interval)}
                for n in 0...1000 {
                    let time=interval*Double(n)/200
                    var copy=t;let sel=copy.select(now:time)!
                    precondition(sel.older>=start && sel.newer<=start+5 && sel.older<=sel.newer && sel.phase>=0 && sel.phase<=1)
                    let position=time/interval-1
                    let expected=position < -0.25 ? 4 : max(0,min(5,position))
                    precondition(abs(Double(sel.older-start)+(sel.older==sel.newer ? 0:sel.phase)-expected)<1e-9)
                    tests+=1
                }
            }
        }
        var t=AmigaPresentationTimeline(interval:.nan)
        t.push(UInt64.max-1,now:0);t.push(UInt64.max,now:0.02)
        let s=t.select(now:Double.greatestFiniteMagnitude)!;precondition(s.older==UInt64.max-1 && s.newer==UInt64.max && s.phase==0)
        t.push(0,now:1);precondition(t.fields==[0])
        print("PASS: \(tests) timeline phase cases incl. counters > 2^53 and UInt64.max, wrap and nonfinite interval")
        var edges=0
        for width in [1,17,320,640,1920,3840] {for height in [1,19,200,480,1080] {
            for vignette in [0.0,0.2,0.5,1.0] {for radius in [0.0,0.05,0.15,0.25] {
                var options=DisplayEngineOptions.standard;options.vignette=vignette;options.cornerRadius=radius
                let size=SIMD2(Float(width),Float(height))
                for y in 0...12 {for x in 0...12 {
                    let local=SIMD2(Float(x)*size.x/12,Float(y)*size.y/12)
                    let f=DisplayEdgeFilter.factor(local:local,size:size,options:options)
                    let opposite=DisplayEdgeFilter.factor(local:size-local,size:size,options:options)
                    precondition(f.isFinite && (0...1).contains(f) && abs(f-opposite)<0.001)
                    if vignette==0 && radius==0 {precondition(f==1)}
                    edges+=1
                }}
            }}
        }}
        print("PASS: \(edges) D2 edge-filter cases, neutral identity, bounds and symmetry")
        var pacingCases=0
        for fps in [50,60,90,120,144,165,240] {
            let budget=1/Double(fps)
            var p=DisplayPacing();p.reset(fps:fps);let token=p.generation
            for i in 0..<90 {
                p.completed(wallSeconds:budget*0.4,gpuSeconds:budget*0.2,ok:true,generation:token)
                precondition(p.depth == (i==89 ? 1:2));pacingCases+=1
            }
            precondition(abs(p.lastWallP90!-budget*0.4)<1e-10 && abs(p.lastGPUP90!-budget*0.2)<1e-10)
            p.queueFull();precondition(p.depth==2)
            for _ in 0..<30 {p.completed(wallSeconds:budget*0.4,gpuSeconds:nil,ok:true,generation:token);pacingCases+=1}
            precondition(p.depth==2 && p.lastGPUP90==nil)
            for _ in 0..<90 {p.completed(wallSeconds:budget*0.4,gpuSeconds:budget*0.2,ok:true,generation:token);pacingCases+=1}
            precondition(p.depth==1)
            for i in 0..<30 {p.completed(wallSeconds:i<26 ? budget*0.4:budget*1.1,gpuSeconds:nil,ok:true,generation:token);pacingCases+=1}
            precondition(p.depth==2 && abs(p.lastWallP90!-budget*1.1)<1e-10)
            p.reset(fps:fps);precondition(p.depth==2 && p.lastWallP90==nil)
            for _ in 0..<90 {p.completed(wallSeconds:0,gpuSeconds:0,ok:true,generation:token);pacingCases+=1}
            precondition(p.depth==2 && p.lastWallP90==nil)
            for _ in 0..<90 {p.completed(wallSeconds:budget*0.4,gpuSeconds:.nan,ok:true,generation:p.generation);pacingCases+=1}
            precondition(p.depth==1 && p.lastGPUP90==nil)
            p.completed(wallSeconds:.nan,gpuSeconds:nil,ok:true,generation:p.generation);precondition(p.depth==2)
            p.completed(wallSeconds:0,gpuSeconds:nil,ok:false,generation:p.generation);precondition(p.depth==2)
        }
        print("PASS: \(pacingCases) D2 completion cases across 7 refresh rates, hysteresis, p90, invalid timestamps, generation reset and pressure")
        var d2=DisplayEngineOptions.standard;d2.adaptiveQueue=true;d2.vignette=0.6;d2.cornerRadius=0.1
        let roundTrip=try JSONDecoder().decode(DisplayEngineOptions.self,from:JSONEncoder().encode(d2));precondition(roundTrip==d2)
        let d1=try JSONDecoder().decode(DisplayEngineOptions.self,from:Data(#"{"queueDepth":1,"integerScaling":true,"telemetry":true}"#.utf8))
        precondition(d1.queueDepth==1 && d1.integerScaling && d1.telemetry && !d1.adaptiveQueue && d1.vignette==0 && d1.cornerRadius==0)
        let malformed=try JSONDecoder().decode(DisplayEngineOptions.self,from:Data(#"{"adaptiveQueue":"bad","vignette":-1,"cornerRadius":100,"queueDepth":1}"#.utf8))
        precondition(!malformed.adaptiveQueue && malformed.vignette==0 && malformed.cornerRadius==0.25 && malformed.queueDepth==1)
        print("PASS: D2 preference roundtrip and D1 migration, malformed fields isolated")
        var surfaceCases=0
        let sizes=[Int.min,-1,0,1,7,17,200,320,480,640,1080,1920,2160,3840,4096,4097,Int.max]
        for w in sizes {for h in sizes {for padding in [-8,-1,0,4,64,1024,64*1024*1024] {
            let validSize=(1...4096).contains(w) && (1...4096).contains(h)
            let stride=validSize ? w*4+padding:padding
            let expected=validSize && stride>=w*4 && stride%4==0 && stride*h<=64*1024*1024
            let l=RTGSurfaceLayout(width:w,height:h,rowBytes:stride)
            precondition((l != nil)==expected)
            if let l=l{precondition(l.byteCount==stride*h && l.rowBytes==stride)}
            surfaceCases+=1
        }}}
        let small=RTGSurfaceLayout(width:17,height:11,rowBytes:80)!
        precondition(small.accepts(Data(count:880)) && !small.accepts(Data(count:879)) && !small.accepts(Data(count:881)))
        precondition(RTGSurfaceLayout(width:4096,height:4096)!.byteCount==64*1024*1024)
        precondition(RTGSurfaceLayout(width:4096,height:4096,rowBytes:16388)==nil)
        var rtgGeometry=0
        for w in [1,17,320,640,720,1280,1920,3840,4096] {for h in [1,13,200,480,576,720,1080,2160,4096] {
            let l=RTGSurfaceLayout(width:w,height:h)!
            for tw in [1,319,640,1280,1920,3840,4096] {for th in [1,199,480,720,1080,2160,4096] {for aspect in [false,true] {for integer in [false,true] {
                var p=CRTProfile.clean;p.aspect43=aspect;p.integerScaling=integer
                let g=l.viewport(targetWidth:tw,targetHeight:th,profile:p)!
                precondition(g==DisplayViewport.fit(width:tw,height:th,sourceWidth:w,sourceHeight:h,aspect43:aspect,integer:integer)!)
                precondition(g.x>=(-1e-8) && g.y>=(-1e-8) && g.x+g.width<=Double(tw)+1e-8 && g.y+g.height<=Double(th)+1e-8)
                rtgGeometry+=1
            }}}}
        }}
        print("PASS: \(surfaceCases) RTG layout cases and \(rtgGeometry) size-aware viewport cases, padding and 64 MiB limit")
        var profileCases=0
        for mode in 0...3 {for mask in CRTMask.allCases {for pitch in 0...3 {for soft in [false,true] {for integer in [false,true] {
            var c=AmigaGameConfiguration();c.engine = .musashi;c.videoStandard = .ntsc;c.presentationFPS=120;c.smoothMotion=true;c.volume=0.19;c.swapPorts=true;c.showFPS=true
            c.displayMode=mode;c.intensity=0.4;c.shadowMask=mask.rawValue;c.maskPitch=pitch;c.maskStrength=0.8;c.maskCompensation=false;c.aspect43=true;c.softPicture=soft
            var o=c.displayOptions;o.integerScaling=integer;o.adaptiveQueue=true;o.queueDepth=1;o.exactTextureReuse=true;o.texturePool=true;o.neonCompare=true;o.adaptiveQuality=true;o.optimizedSampling=true;o.phosphorGlow=0.4;o.telemetry=true;o.tone.gamma=1.2;o.vignette=0.3;o.cornerRadius=0.11;o.scaleFilter=soft ? .lanczos2:.bicubic;c.displayEngine=o
            let saved=CRTProfile.capture(c)
            var target=c;target.displayMode=0;target.shadowMask=1;target.intensity=0;target.softPicture = !soft
            var t=target.displayOptions;t.integerScaling = !integer;t.tone = .neutral;t.cornerRadius=0;t.phosphorGlow=0;t.scaleFilter = .legacy;target.displayEngine=t
            saved.apply(to:&target);precondition(target==c)
            let decoded=try JSONDecoder().decode(CRTProfile.self,from:JSONEncoder().encode(saved));precondition(decoded==saved)
            profileCases+=1
        }}}}}
        var lib=CRTProfileLibrary();let profile=CRTProfile.clean
        precondition(!lib.save(name:" ",profile:profile) && !lib.save(name:"a\u{0000}b",profile:profile) && !lib.save(name:String(repeating:"é",count:33),profile:profile))
        precondition(lib.save(name:"  Arcade  ",profile:profile) && lib.entries[0].name=="Arcade" && !lib.save(name:"arcade",profile:profile))
        for i in 1..<16 {precondition(lib.save(name:"Profile \(i)",profile:profile))}
        precondition(!lib.save(name:"Overflow",profile:profile) && !lib.remove(at:-1) && lib.remove(at:15))
        precondition(lib.save(name:"New",profile:profile) && lib.entries.count==16)
        let libData=try JSONEncoder().encode(lib),reloaded=try JSONDecoder().decode(CRTProfileLibrary.self,from:libData);precondition(reloaded==lib)
        var c=AmigaGameConfiguration();c.crtProfiles=lib;c.volume=0.21;c.videoStandard = .ntsc
        let profileJSON=try JSONEncoder().encode(c),round=try JSONDecoder().decode(AmigaGameConfiguration.self,from:profileJSON);precondition(round==c)
        var object=try JSONSerialization.jsonObject(with:profileJSON) as! [String:Any]
        object["crtProfiles"]=["entries":[["name":"bad","profile":5],["name":"valid","profile":try JSONSerialization.jsonObject(with:JSONEncoder().encode(profile))]]]
        let repaired=try JSONDecoder().decode(AmigaGameConfiguration.self,from:JSONSerialization.data(withJSONObject:object));precondition(repaired.volume==0.21 && repaired.video == .ntsc && repaired.crtProfiles?.entries.count==1 && repaired.crtProfiles?.entries.first?.name=="valid")
        object["crtProfiles"]="invalid"
        let invalidProfiles=try JSONDecoder().decode(AmigaGameConfiguration.self,from:JSONSerialization.data(withJSONObject:object));precondition(invalidProfiles.volume==0.21 && invalidProfiles.crtProfiles?.entries.isEmpty==true)
        print("PASS: \(profileCases) CRT profile roundtrips and appearance isolation, 16-profile capacity, malformed entry recovery and duplicate guards")
    }
}

// D4 portable qualification: analytical fixtures, legacy migrations,
// boundary access, symmetry and kernel normalization (no Metal execution).
func checkDisplayScaleFilters()throws {
    let modes=DisplayScaleFilter.allCases
    precondition(modes.count==6 && modes.map{$0.rawValue}==Array(0...5) && Set(modes.map{$0.key}).count==6)
    var count=0
    for f in modes {
        for w in [1,2,7,17,320,4096] {for h in [1,2,5,11,200,4096] {
            for i in -1...9 {for j in -1...9 {
                let uv=SIMD2(Double(i)/8,Double(j)/8)
                let constant=SIMD4<Double>(0.125,0.5,0.875,1)
                let p=f.reference(uv:uv,width:w,height:h){x,y in
                    precondition(x>=0 && x<w && y>=0 && y<h);return constant
                }!
                for k in 0..<4{precondition(abs(p[k]-constant[k])<1e-10)}
                // Symmetry under horizontal and vertical mirroring for continuous filters.
                let a=f.reference(uv:uv,width:w,height:h){x,y in
                    precondition(x>=0 && x<w && y>=0 && y<h)
                    return SIMD4(Double(x%19)/18,Double(y%17)/16,Double((x+y)%11)/10,1)
                }!
                for k in 0..<4{precondition(a[k].isFinite && (-1e-10...1.0000000001).contains(a[k]))}
                if f != .nearest && f != .legacy {
                    let b=f.reference(uv:SIMD2(1-uv.x,1-uv.y),width:w,height:h){x,y in
                        let xx=w-1-x,yy=h-1-y
                        return SIMD4(Double(xx%19)/18,Double(yy%17)/16,Double((xx+yy)%11)/10,1)
                    }!
                    for k in 0..<4{precondition(abs(a[k]-b[k])<1e-9)}
                }
                count+=1
            }}
        }}
        // Identity at every texel center (including the 1-pixel edge).
        for y in 0..<11 {for x in 0..<17 {
            func pixel(_ a:Int,_ b:Int)->SIMD4<Double>{SIMD4(Double(a)/16,Double(b)/10,Double((a+b)%7)/6,Double((a^b)%13)/12)}
            let p=f.reference(uv:SIMD2((Double(x)+0.5)/17,(Double(y)+0.5)/11),width:17,height:11,read:pixel)!
            for k in 0..<4{precondition(abs(p[k]-pixel(x,y)[k])<1e-10)}
            count+=1
        }}
        for i in 0...1000 where f.isAdvanced {
            let phase=Double(i)/1000,r=f.radius
            var total=0.0
            for k in (1-r)...r {let v=f.weight(Double(k)-phase);precondition(v.isFinite);total+=v}
            precondition(total>0.95 && total<1.05);count+=1
        }
        // Fixed support advanced filters are upscalers; downscale is explicit bilinear.
        for tw in [1,160,320,640,960]{for th in [1,100,200,400,600]{
            let g=DisplayViewport.fit(width:tw,height:th,sourceWidth:320,sourceHeight:200,aspect43:false,integer:false)!
            let reduced=g.width+1e-8<320 || g.height+1e-8<200
            precondition(f.effective(sourceWidth:320,sourceHeight:200,viewport:g)==(f.isAdvanced && reduced ? .bilinear:f));count+=1
        }}
    }
    let edge:(Int,Int)->SIMD4<Double>={x,_ in SIMD4(repeating:x==0 ? 0:1)}
    let q=SIMD2<Double>(0.375,0.5)
    precondition(DisplayScaleFilter.legacy.reference(uv:q,width:2,height:1,read:edge)!.x==0)
    precondition(DisplayScaleFilter.legacy.reference(uv:q,width:2,height:1,softPicture:true,read:edge)!.x==0.25)
    precondition(abs(DisplayScaleFilter.bicubic.reference(uv:q,width:2,height:1,read:edge)!.x-0.203125)<1e-12)
    precondition(DisplayScaleFilter.bicubic.weight(0.5)==0.5625 && DisplayScaleFilter.bicubic.weight(1.5)==(-0.0625))
    for f in modes {precondition(f.reference(uv:SIMD2(.nan,0),width:1,height:1,read:edge)==nil && f.reference(uv:.zero,width:0,height:1,read:edge)==nil)}
    let old=try JSONDecoder().decode(DisplayEngineOptions.self,from:Data(#"{"integerScaling":true,"queueDepth":1}"#.utf8))
    precondition(old.scaleFilter == .legacy && old.integerScaling && old.queueDepth==1)
    let bad=try JSONDecoder().decode(DisplayEngineOptions.self,from:Data(#"{"scaleFilter":99,"queueDepth":1}"#.utf8))
    precondition(bad.scaleFilter == .legacy && bad.queueDepth==1)
    for f in modes {
        var o=DisplayEngineOptions.standard;o.scaleFilter=f
        let restored=try JSONDecoder().decode(DisplayEngineOptions.self,from:JSONEncoder().encode(o));precondition(restored==o)
        var p=CRTProfile.clean;p.scaleFilter=f == .legacy ? nil:f;p.mask=3;p.normalize()
        let d=try JSONEncoder().encode(p),decoded=try JSONDecoder().decode(CRTProfile.self,from:d)
        precondition(decoded==p && decoded.options.scaleFilter==f)
        var legacy=try JSONSerialization.jsonObject(with:d) as! [String:Any];legacy.removeValue(forKey:"scaleFilter")
        let original=try JSONDecoder().decode(CRTProfile.self,from:JSONSerialization.data(withJSONObject:legacy));precondition(original.mask==3 && original.options.scaleFilter == .legacy)
        legacy["scaleFilter"]=999
        let invalid=try JSONDecoder().decode(CRTProfile.self,from:JSONSerialization.data(withJSONObject:legacy));precondition(invalid.mask==3 && invalid.options.scaleFilter == .legacy)
    }
    print("PASS: \(count) D4 spatial filter fixtures, constant preservation, texel centers, clamped access, symmetry, kernels, downscale policy and migration")
}

// D5: validate logical ownership, eviction, budget, disable/re-enable, and
// concurrent completion-like release using CPU stand-ins for Metal resources.
func checkDisplayPool()throws {
    final class Resource {let id:Int;init(_ id:Int){self.id=id}}
    let pool=DisplayLeasePool<Int,Resource>(limit:2,budget:128)
    var next=0
    func acquire(_ key:Int,_ bytes:Int=64)->DisplayResourceLease<Resource>{
        pool.checkout(key:key,bytes:bytes){next+=1;return Resource(next)}!
    }
    var off:DisplayResourceLease<Resource>?=acquire(1);precondition(off!.resource.id==1 && pool.snapshot.active==0)
    off=nil;pool.setEnabled(true)
    var a:DisplayResourceLease<Resource>?=acquire(1),b:DisplayResourceLease<Resource>?=acquire(1)
    precondition(a!.resource !== b!.resource && pool.snapshot.active==2 && pool.snapshot.logicalBytes==128)
    // The CPU can drop its copy while a GPU/history pin retains the same lease.
    let oldID=a!.resource.id
    let pin=DisplayCompletionPin([a!]);a=nil
    var bypass:DisplayResourceLease<Resource>?=acquire(1)
    precondition(bypass!.resource.id != oldID && bypass!.resource !== b!.resource && pool.snapshot.active==2)
    bypass=nil;pin.release();pin.release()
    precondition(pool.snapshot.idle==1 && pool.snapshot.active==1)
    a=acquire(1);precondition(a!.resource.id==oldID && pool.snapshot.hits==1)
    b=nil;a=nil;precondition(pool.snapshot.idle==2 && pool.snapshot.active==0)
    // Different sizes and keys evict only idle entries. No reuse across keys.
    a=acquire(2,128);precondition(a!.resource.id != oldID && pool.snapshot.idle==0 && pool.snapshot.logicalBytes==128)
    pool.setEnabled(false);precondition(pool.snapshot.active==1 && pool.snapshot.logicalBytes==128)
    pool.setEnabled(true);a=nil;precondition(pool.snapshot.active==0 && pool.snapshot.idle==0 && pool.snapshot.logicalBytes==0)
    a=acquire(3);a=nil;pool.purgeIdle();precondition(pool.snapshot.logicalBytes==0)
    precondition(pool.checkout(key:1,bytes:0,allocate:{Resource(-1)})==nil)
    let saved=pool.snapshot;precondition(pool.checkout(key:1,bytes:64,allocate:{nil})==nil && pool.snapshot==saved)
    a=acquire(5,129);precondition(pool.snapshot.active==0 && pool.snapshot.logicalBytes==0);a=nil
    // Simulated frame history and two in-flight jobs; all active resources
    // must be distinct. Random, deterministic release order and dimensions.
    let sim=DisplayLeasePool<Int,Resource>(limit:12,budget:768)
    sim.setEnabled(true);var live=[DisplayResourceLease<Resource>](),state:UInt64=123
    for step in 0..<20000 {
        state=state &* 6364136223846793005 &+ 1
        if step%127==0{sim.setEnabled(false);sim.setEnabled(true)}
        if step%113==0{sim.purgeIdle()}
        if !live.isEmpty && (state>>32)%3==0{live.remove(at:Int((state>>40)%UInt64(live.count)))}
        else{
            let k=Int((state>>33)%5),bytes=(k+1)*32
            let x=sim.checkout(key:k,bytes:bytes){next+=1;return Resource(next)}!
            precondition(!live.contains(where:{$0.resource === x.resource}));live.append(x)
            if live.count>24{live.removeFirst()}
        }
        let v=sim.snapshot;precondition(v.active>=0 && v.idle>=0 && v.active+v.idle<=12 && v.logicalBytes>=0 && v.logicalBytes<=768)
    }
    live.removeAll();sim.purgeIdle();precondition(sim.snapshot.logicalBytes==0 && sim.snapshot.active==0 && sim.snapshot.idle==0)
    // Concurrent completion-like returns. Protect the external identity set
    // independently to detect simultaneous leases of the same resource.
    let concurrent=DisplayLeasePool<Int,Resource>(limit:6,budget:384);concurrent.setEnabled(true)
    let testLock=NSLock();var active=Set<ObjectIdentifier>()
    DispatchQueue.concurrentPerform(iterations:4000){i in
        let token=concurrent.checkout(key:i%3,bytes:64){Resource(i)}!
        let id=ObjectIdentifier(token.resource)
        testLock.lock();precondition(active.insert(id).inserted);testLock.unlock()
        let stats=concurrent.snapshot;precondition(stats.active+stats.idle<=6 && stats.logicalBytes<=384)
        testLock.lock();precondition(active.remove(id) != nil);testLock.unlock()
        withExtendedLifetime(token){}
    }
    concurrent.purgeIdle();precondition(active.isEmpty && concurrent.snapshot.active==0 && concurrent.snapshot.logicalBytes==0)
    let old=try JSONDecoder().decode(DisplayEngineOptions.self,from:Data(#"{"exactTextureReuse":true,"scaleFilter":5}"#.utf8))
    precondition(!old.texturePool && !old.neonCompare && old.exactTextureReuse && old.scaleFilter == .lanczos3)
    var o=old;o.texturePool=true;o.neonCompare=true
    let decoded=try JSONDecoder().decode(DisplayEngineOptions.self,from:JSONEncoder().encode(o));precondition(decoded==o)
    let malformed=try JSONDecoder().decode(DisplayEngineOptions.self,from:Data(#"{"texturePool":"bad","neonCompare":5,"queueDepth":1}"#.utf8))
    precondition(!malformed.texturePool && !malformed.neonCompare && malformed.queueDepth==1)
    var h=DisplayTextureHistory();var comparisons=0
    for n in 0...256{
        let data=Data((0..<n).map{UInt8(truncatingIfNeeded:$0*13+n)})
        h.publish(data,enabled:true)
        precondition(h.canReuse(data,enabled:true,neon:true) && h.canReuse(data,enabled:true) && !h.canReuse(data,enabled:false,neon:true))
        if n>0{var altered=data;altered[n-1]^=1;precondition(!h.canReuse(altered,enabled:true,neon:true))}
        comparisons+=1
    }
    print("PASS: 24000 D5 pool operations, lease pinning, budget, fallback, eviction, disable, concurrent returns; \(comparisons) Swift comparison fixtures and preference migration; native NEON=\(DisplayTextureHistory.neonAvailable)")
}

// D6 portable quality, signed separable filter equivalence and SDR glow.
func checkDisplayD6()throws {
    var count=0
    for fps in [50,60,90,120,144,165,240] {
        let budget=1/Double(fps)
        for f in DisplayScaleFilter.allCases {for enabled in [false,true] {
            let g=DisplayViewport.fit(width:960,height:600,sourceWidth:320,sourceHeight:200,aspect43:false,integer:false)!
            var q=DisplayAdaptiveQuality()
            precondition(q.prepare(requested:f,fps:fps,viewport:g,enabled:enabled)==f)
            let tiers:[DisplayScaleFilter]
            switch f {
            case .lanczos3:tiers=[.lanczos3,.lanczos2,.bicubic,.bilinear]
            case .lanczos2:tiers=[.lanczos2,.bicubic,.bilinear]
            case .bicubic:tiers=[.bicubic,.bilinear]
            default:tiers=[f]
            }
            for i in 0..<max(1,tiers.count-1) {
                let before=q.effective,token=q.generation
                for n in 0..<60 {
                    q.completed(gpuSeconds:budget*0.95,ok:true,generation:token)
                    if n<59{precondition(q.effective==before)};count+=1
                }
                precondition(q.effective==(enabled ? tiers[min(i+1,tiers.count-1)]:f))
                // Ignore completions from a previous tier or context.
                if q.generation != token {
                    for _ in 0..<300{q.completed(gpuSeconds:budget*0.95,ok:true,generation:token);count+=1}
                    precondition(q.effective==tiers[min(i+1,tiers.count-1)])
                }
            }
            if enabled && f.isAdvanced {
                let token=q.generation
                for _ in 0..<60{q.completed(gpuSeconds:budget*0.95,ok:true,generation:token);count+=1}
                precondition(q.effective == .bilinear && q.lastP90 != nil)
                // Missing/invalid timings never promote a filter.
                for invalid:Double? in [nil,0,-1,.nan,.infinity,11] {
                    for _ in 0..<239{q.completed(gpuSeconds:budget*0.2,ok:true,generation:token);count+=1}
                    q.completed(gpuSeconds:invalid,ok:true,generation:token);count+=1
                    precondition(q.effective == .bilinear && q.lastP90==nil)
                }
                for i in stride(from:tiers.count-1,to:0,by:-1) {
                    let token=q.generation
                    for n in 0..<240 {
                        q.completed(gpuSeconds:budget*0.2,ok:true,generation:token);count+=1
                        if n<239{precondition(q.effective==tiers[i])}
                    }
                    precondition(q.effective==tiers[i-1])
                }
            }
            precondition(q.effective==f)
            let old=q.generation
            _=q.prepare(requested:f,fps:fps,viewport:g,enabled:enabled);precondition(q.generation==old)
            let changed=DisplayViewport.fit(width:640,height:400,sourceWidth:320,sourceHeight:200,aspect43:false,integer:false)!
            _=q.prepare(requested:f,fps:fps,viewport:changed,enabled:enabled);precondition(q.generation != old && q.effective==f && q.lastP90==nil)
            q.invalidate();precondition(q.context==nil)
        }}
    }
    var comparisons=0
    for f in DisplayScaleFilter.allCases {for w in [1,2,7,17,320] {for h in [1,3,11,200] {
        func px(_ x:Int,_ y:Int)->SIMD4<Double>{
            precondition(x>=0 && x<w && y>=0 && y<h)
            return SIMD4(Double((x*13+y*71)%256)/255,Double((x*37+y*17)%256)/255,Double((x^y)%256)/255,Double((x*3+y*11)%256)/255)
        }
        for i in -1...17 {for j in -1...17 {
            let uv=SIMD2(Double(i)/16,Double(j)/16)
            let a=f.reference(uv:uv,width:w,height:h,read:px)!,b=f.reference(uv:uv,width:w,height:h,optimized:true,read:px)!
            for k in 0..<4{precondition(abs(a[k]-b[k])<1e-10)}
            comparisons+=1
        }}
    }}}
    var glowCases=0
    for a in [0.0,0.2,0.6,1] {for b in [0.0,0.25,0.5,0.75,1] {for c in [0.0,0.5,1] {
        for strength in [0.0,0.25,0.5,1,2,.nan,-1] {
            let raw=SIMD4<Double>(a,b,c,0.37),neighbors:[SIMD3<Double>]=[SIMD3(b,c,a),SIMD3(c,a,b),SIMD3(a,b,c),SIMD3(repeating:0)]
            let result=DisplayPhosphorGlow.reference(raw,neighbors:neighbors,strength:strength)
            precondition(result.w==raw.w && (0...1).contains(result.x) && (0...1).contains(result.y) && (0...1).contains(result.z))
            if !strength.isFinite || strength<=0{precondition(result==raw)}
            else {for k in 0..<3{precondition(result[k]>=raw[k])}}
            glowCases+=1
        }
    }}}
    let black=SIMD4<Double>(0,0,0,1),white=SIMD3<Double>(repeating:1),zero=SIMD3<Double>.zero
    precondition(DisplayPhosphorGlow.reference(black,neighbors:[white,zero,zero,zero],strength:1)==SIMD4(0.125,0.125,0.125,1))
    precondition(DisplayPhosphorGlow.reference(black,neighbors:[zero,zero,zero,zero],strength:1)==black)
    var opt=try JSONDecoder().decode(DisplayEngineOptions.self,from:Data(#"{"texturePool":true,"scaleFilter":5}"#.utf8))
    precondition(opt.texturePool && opt.scaleFilter == .lanczos3 && !opt.adaptiveQuality && !opt.optimizedSampling && opt.phosphorGlow==0)
    opt.adaptiveQuality=true;opt.optimizedSampling=true;opt.phosphorGlow=0.5
    let restored=try JSONDecoder().decode(DisplayEngineOptions.self,from:JSONEncoder().encode(opt));precondition(restored==opt)
    let invalid=try JSONDecoder().decode(DisplayEngineOptions.self,from:Data(#"{"adaptiveQuality":1,"optimizedSampling":"bad","phosphorGlow":3,"queueDepth":1}"#.utf8))
    precondition(!invalid.adaptiveQuality && !invalid.optimizedSampling && invalid.phosphorGlow==1 && invalid.queueDepth==1)
    var p=CRTProfile.clean;p.phosphorGlow=0.5
    let profile=try JSONDecoder().decode(CRTProfile.self,from:JSONEncoder().encode(p))
    precondition(profile==p && profile.options.phosphorGlow==0.5 && !profile.options.optimizedSampling && !profile.options.adaptiveQuality)
    print("PASS: \(count) D6 quality completion decisions, \(comparisons) separable filter parity fixtures, \(glowCases) SDR glow fixtures and preference migration")
}
