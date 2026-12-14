import Foundation

@main struct OptionsTest {
    static func main() throws {
        func require(_ value:@autoclosure ()->Bool,_ message:String="assertion") {if !value(){fatalError(message)}}
        let all=Set(SagaFeature.allCases),ops=Set(SagaOperation.allCases)
        let empty=SagaCapabilities.currentLotus
        let full=SagaCapabilities(chipsets:Set(SagaChipset.allCases),features:all,displayRates:[50,60,90,120,144,165,240],autoDisplayRate:true,hostSurfaces:true,neonOperations:ops,metalOperations:ops)
        var exhaustive=0
        for mask in 0..<(1<<SagaFeature.allCases.count){
            var s=SagaOptions.classic
            for (i,f) in SagaFeature.allCases.enumerated(){s.set(f,(mask & (1<<i)) != 0)}
            let unavailable=s.resolve(empty),available=s.resolve(full)
            require(unavailable.features.isEmpty);require(unavailable.featureReasons.count==s.features.count)
            let expected=s.features.subtracting(s.features.contains(.trueColor) && !s.features.contains(.chunkyGraphics) ? [.trueColor] : [])
            require(available.features==expected,"independence or prerequisite failure")
            require(available.chipset == .ocs && available.backend == .original && available.refresh == .original)
            exhaustive+=1
        }
        var settings=0
        for c in SagaChipset.allCases{for b in SagaBackend.allCases{for r in SagaRefresh.allCases{
            var s=SagaOptions.classic;s.chipset=c;s.backend=b;s.refresh=r
            let a=s.resolve(empty),f=s.resolve(full)
            require(a.chipset == .ocs && a.backend == .original && a.refresh == .original)
            require(f.chipset==c && f.backend==b && f.refresh==r)
            require(f.features.isEmpty);require(s.features.isEmpty)
            settings+=1
        }}}
        var decisions=0
        for b in SagaBackend.allCases {for op in SagaOperation.allCases {for bits in 0..<32 {for bytes in [-1,0,1,63,64,1000000] {for limit in [nil,0,-1,64] as [Int?] {for cpuLimit in [nil,0,-1,16] as [Int?] {
            var s=SagaOptions.classic;s.backend=b
            var caps=full;if bits&16==0{caps.metalOperations=[]};if bits&8==0{caps.neonOperations=[]}
            let w=SagaWork(operation:op,bytes:bytes,detached:bits&1 != 0,gpuResidentDestination:bits&2 != 0,gpuInputsReady:bits&4 != 0,neonFormatSupported:bits&8 != 0)
            let calibration=SagaCalibration(gpuMinimumBytes:limit.map{[op:$0]} ?? [:],neonMinimumBytes:cpuLimit.map{[op:$0]} ?? [:])
            let choice=s.resolve(caps).choose(w,caps:caps,calibration:calibration).execution
            let n=bits&8 != 0,m=bits&16 != 0 && bits&2 != 0 && bits&4 != 0
            let want:SagaExecution
            if b == .original || !w.detached {want = .original}
            else if bytes<=0 {want = .scalar}
            else{switch b{case .original:want = .original;case .scalar:want = .scalar;case .neon:want = n ? .neon:.scalar;case .metal:want = m ? .metal:.scalar;case .hybrid:want = m && (limit ?? 0)>0 && bytes >= limit! ? .metal:(n ? .neon:.scalar);case .auto:want = m && (limit ?? 0)>0 && bytes >= limit! ? .metal:(n && (cpuLimit ?? 0)>0 && bytes >= cpuLimit! ? .neon:.scalar)}}
            require(choice==want,"backend mismatch")
            require(s.resolve(empty).choose(w,caps:empty,calibration:calibration).execution == .original)
            decisions+=1
        }}}}}}
        let legacy=try JSONDecoder().decode(SagaOptions.self,from:Data("{}".utf8));require(legacy == .classic)
        let unknown=try JSONDecoder().decode(SagaOptions.self,from:Data("{\"chipset\":\"unknown\",\"backend\":0,\"refresh\":\"hz120\",\"features\":[\"hdr\",\"future\"]}".utf8));require(unknown.chipset == .ocs && unknown.backend == .original && unknown.refresh == .hz120 && unknown.features == [.hdr])
        var a=SagaProfileArchive();var custom=SagaOptions.classic;custom.chipset = .saga;custom.backend = .hybrid;custom.refresh = .hz120;custom.features=[.trueColor,.chunkyGraphics,.hdr]
        a.active=custom;try a.save("  Racing  ",options:custom);a.restoreClassic();require(a.active == .classic && a.profiles.count==1);a.load("Racing");require(a.active == custom)
        let data=try a.encodeArchive(),b=try SagaProfileArchive.decodeArchive(data);require(a==b);let encodedAgain=try b.encodeArchive();require(data==encodedAgain)
        try a.save("Racing",options:.classic);require(a.profiles.count==1);a.load("Racing");require(a.active == .classic)
        func mustFail(_ f:()throws->Void){do{try f();fatalError("expected failure")}catch{}}
        mustFail{try a.save("   ",options:.classic)};mustFail{try a.save("X\nY",options:.classic)}
        for i in 0..<31{try a.save("Profile \(i)",options:custom)};require(a.profiles.count==32);mustFail{try a.save("33rd",options:custom)}
        mustFail{_ = try SagaProfileArchive.decodeArchive(Data(repeating:0,count:65537))}
        mustFail{_ = try SagaProfileArchive.decodeArchive(Data("{\"schema\":2,\"active\":{},\"profiles\":[]}".utf8))}
        mustFail{_ = try SagaProfileArchive.decodeArchive(Data("{\"schema\":1,\"active\":{},\"profiles\":[{\"name\":\"X\",\"options\":{}},{\"name\":\"X\",\"options\":{}}]}".utf8))}
        let name="SagaTest."+UUID().uuidString;let defaults=UserDefaults(suiteName:name)!;defer{defaults.removePersistentDomain(forName:name)}
        let initial=try SagaProfileArchive.load(from:defaults);require(initial == .init());try a.save(to:defaults);let roundtrip=try SagaProfileArchive.load(from:defaults);require(roundtrip == a)
        defaults.set(Data([0xff]),forKey:SagaProfileArchive.defaultsKey);mustFail{_ = try SagaProfileArchive.load(from:defaults)};require(defaults.data(forKey:SagaProfileArchive.defaultsKey)==Data([0xff]))
        print("PASS: \(exhaustive) independent feature combinations, \(settings) chipset/backend/refresh combinations, \(decisions) backend policy cases; archive migration, deterministic JSON, limits, named profiles, Classic restore, UserDefaults and corrupt data guards")
    }
}
