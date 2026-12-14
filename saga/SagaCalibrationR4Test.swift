import Foundation
@main struct CalibrationTest {
 static func main(){
    let id=UUID(),device="fixture-device",base=SagaSampleStats(Array(repeating:100,count:11))!,fast=SagaSampleStats(Array(repeating:60,count:11))!,slow=SagaSampleStats(Array(repeating:95,count:11))!,spiky=SagaSampleStats([50,50,50,50,50,50,50,50,50,200,200])!
    precondition(SagaSampleStats([])==nil && SagaSampleStats(Array(repeating:0,count:11))==nil)
    precondition(fast.beats(base) && !slow.beats(base) && !spiky.beats(base))
    var count=0
    for f in SagaDecodeFormat.allCases {for dst in [SagaDestination.hostRGBA,.readyTexture] {for w in [64,320,1920] {for h in [1,200] {for bits in 0..<128 {
        let key=SagaDecodeKey(format:f,width:w,height:h,sourceStride:w*f.bpp+3,destination:dst)
        var session=SagaDecodeCalibrationSession(device:device,id:id)
        let n=bits&1 != 0, m=bits&2 != 0, np=bits&4 != 0, mp=bits&8 != 0, ready=bits&16 != 0, attached=bits&32 != 0, same=bits&64 != 0
        let metalStats=dst == .readyTexture ? fast:nil
        precondition(session.record(.init(key:key,scalar:base,neon:slow,metal:metalStats,neonParity:np,metalParity:mp)))
        precondition(!session.record(.init(key:key,scalar:base,neon:nil,metal:nil,neonParity:false,metalParity:false)))
        for p in SagaBackend.allCases {
            let choice=session.select(key:key,policy:p,sessionID:same ? id:UUID(),device:device,detached:!attached,hostSurfaces:true,neonQualified:n,metalQualified:m,gpuInputsReady:ready)
            let expected:SagaExecution
            if attached || p == .original {expected = .original}
            else if p == .neon && n && f.vectorized {expected = .neon}
            else if p == .metal && m && ready && dst == .readyTexture {expected = .metal}
            else if (p == .auto || p == .hybrid) && same && m && mp && ready && dst == .readyTexture {expected = .metal}
            else {expected = .scalar}
            precondition(choice==expected);count+=1
        }
    }}}}}
    let k=SagaDecodeKey(format:.rgb565BE,width:320,height:200,sourceStride:640,destination:.readyTexture)
    var s=SagaDecodeCalibrationSession(device:device,id:id)
    precondition(s.record(.init(key:k,scalar:base,neon:fast,metal:slow,neonParity:true,metalParity:true)))
    func choice(_ key:SagaDecodeKey,_ name:String=device)->SagaExecution{s.select(key:key,policy:.auto,sessionID:id,device:name,detached:true,hostSurfaces:true,neonQualified:true,metalQualified:true,gpuInputsReady:true)}
    precondition(choice(k) == .neon && choice(k,"different") == .scalar)
    precondition(choice(.init(format:.rgb565LE,width:320,height:200,sourceStride:640,destination:.readyTexture)) == .scalar)
    precondition(choice(.init(format:.rgb565BE,width:320,height:200,sourceStride:641,destination:.readyTexture)) == .scalar)
    precondition(choice(.init(format:.rgb565BE,width:321,height:200,sourceStride:642,destination:.readyTexture)) == .scalar)
    print("PASS: \(count) exact-key routing decisions; parity, tail latency, session, device, stride and format guards")
 }
}
