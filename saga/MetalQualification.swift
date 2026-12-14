// Standalone GPU parity test. macOS only; no proprietary game input.
import Foundation
import Metal

enum SagaTestError: Error { case noDevice, allocation, encoder, gpu, mismatch(String) }
struct Rng {
    var state: UInt32 = 0x5a6a1234
    mutating func byte() -> UInt8 {state ^= state << 13; state ^= state >> 17; state ^= state << 5; return UInt8(truncatingIfNeeded:state)}
    mutating func bytes(_ n:Int) -> [UInt8] {(0..<n).map{_ in byte()}}
}
func reference(_ s:[UInt8], _ i:Int,_ f:Int,_ p:[UInt8])->[UInt8] {
    if f==0 {let a=Int(s[i])*4;return Array(p[a..<a+4])}
    if f>=5 {return [s[i+(f==7 ? 2:0)],s[i+1],s[i+(f==7 ? 0:2)],f==5 ? 255:s[i+3]]}
    let v=(f==1||f==3) ? Int(s[i])*256+Int(s[i+1]):Int(s[i+1])*256+Int(s[i])
    let g=f>=3 ? 6:5
    func e(_ x:Int,_ n:Int)->UInt8 {UInt8(n==5 ? x*8+x/4:x*4+x/16)}
    return [e((v>>(g+5))%32,5),e((v>>5)%(1<<g),g),e(v%32,5),255]
}
@main struct Qualification {
    static func main() throws {
        guard let device=MTLCreateSystemDefaultDevice(),let queue=device.makeCommandQueue() else {throw SagaTestError.noDevice}
        let path=CommandLine.arguments.count>1 ? CommandLine.arguments[1]:"SagaKernels.metal"
        let engine=try SagaMetal(device:device,source:String(contentsOfFile:path,encoding:.utf8))
        func buffer(_ bytes:[UInt8]) throws -> MTLBuffer {try bytes.withUnsafeBytes { b in
            guard let p=b.baseAddress,let result=device.makeBuffer(bytes:p,length:b.count,options:.storageModeShared) else {throw SagaTestError.allocation};return result}}
        func output(_ n:Int) throws -> MTLBuffer {guard let b=device.makeBuffer(length:n,options:.storageModeShared) else {throw SagaTestError.allocation};return b}
        func command() throws -> MTLCommandBuffer {guard let cb=queue.makeCommandBuffer() else {throw SagaTestError.encoder};return cb}
        func finish(_ cb:MTLCommandBuffer) throws {cb.commit();cb.waitUntilCompleted();guard cb.status == .completed else {throw cb.error ?? SagaTestError.gpu}}
        // Readback only in the qualification harness. Runtime textures stay GPU-resident.
        func readback(_ cb:MTLCommandBuffer,_ t:MTLTexture) throws -> (MTLBuffer,Int) {
            let pitch=((t.width*4+255)/256)*256, out=try output(pitch*t.height)
            guard let e=cb.makeBlitCommandEncoder() else {throw SagaTestError.encoder}
            e.copy(from:t,sourceSlice:0,sourceLevel:0,sourceOrigin:MTLOrigin(x:0,y:0,z:0),sourceSize:MTLSize(width:t.width,height:t.height,depth:1),to:out,destinationOffset:0,destinationBytesPerRow:pitch,destinationBytesPerImage:pitch*t.height)
            e.endEncoding();return (out,pitch)
        }
        var rng=Rng();let p=rng.bytes(1024),pb=try buffer(p);var pixels=0,logic=0,pips=0
        for f in SagaMetal.Format.allCases {for (w,h) in [(1,1),(7,3),(17,5),(320,200),(1920,1080)] {
            let bpp=f.bytesPerPixel,stride=w*bpp+3
            let s=rng.bytes(stride*h),sb=try buffer(s),t=try engine.texture(width:w,height:h),cb=try command()
            try engine.encodeDecode(cb,source:sb,stride:stride,format:f,palette:pb,destination:t)
            let (o,pitch)=try readback(cb,t);try finish(cb)
            let r=o.contents().assumingMemoryBound(to:UInt8.self)
            for y in 0..<h {for x in 0..<w {let e=reference(s,y*stride+x*bpp,Int(f.rawValue),p);let i=y*pitch+x*4
                if (0..<4).contains(where:{r[i+$0] != e[$0]}) {throw SagaTestError.mismatch("decode format \(f) at \(x),\(y)")}}}
            pixels += w*h
        }}
        let n=257,a=rng.bytes(n),b=rng.bytes(n),c=rng.bytes(n),ab=try buffer(a),bb=try buffer(b),cc=try buffer(c),o=try output(n)
        for t in 0..<256 {let cb=try command();try engine.encodeMinterm(cb,a:ab,b:bb,c:cc,d:o,count:n,table:UInt8(t));try finish(cb)
            let r=o.contents().assumingMemoryBound(to:UInt8.self)
            for i in 0..<n {var v:UInt8=0;for bit in 0..<8 {let k=(Int((a[i]>>bit)&1)<<2)|(Int((b[i]>>bit)&1)<<1)|Int((c[i]>>bit)&1);v |= UInt8((t>>k)&1)<<bit};if r[i] != v{throw SagaTestError.mismatch("minterm \(t), \(i)")}};logic += n
        }
        let w=9,h=7,sw=6,sh=4,base=rng.bytes(w*h*4),overlay=rng.bytes(sw*sh*4),baseB=try buffer(base),overlayB=try buffer(overlay)
        let st=try engine.texture(width:sw,height:sh),dt=try engine.texture(width:w,height:h)
        let initCB=try command();try engine.encodeDecode(initCB,source:overlayB,stride:sw*4,format:.rgba32,destination:st);try finish(initCB)
        for y in -8...8 {for x in -10...10 {
            let cb=try command();try engine.encodeDecode(cb,source:baseB,stride:w*4,format:.rgba32,destination:dt)
            try engine.encodePIP(cb,source:st,destination:dt,x:Int32(x),y:Int32(y))
            let (o,pitch)=try readback(cb,dt);try finish(cb);let r=o.contents().assumingMemoryBound(to:UInt8.self)
            for j in 0..<h {for i in 0..<w {let sx=i-x,sy=j-y;let on=sx>=0 && sx<sw && sy>=0 && sy<sh
                for k in 0..<4 {let expected=on ? overlay[(sy*sw+sx)*4+k] : base[(j*w+i)*4+k];if r[j*pitch+i*4+k] != expected {throw SagaTestError.mismatch("PIP \(x),\(y)")}}}}
            pips += 1
        }}
        let guardCB=try command()
        func expectInvalid(_ body:() throws -> Void) throws {do{try body();throw SagaTestError.mismatch("accepted invalid argument")}catch SagaMetal.Failure.invalid{}}
        try expectInvalid{try engine.encodeDecode(guardCB,source:baseB,stride:1,format:.rgba32,destination:dt)}
        try expectInvalid{try engine.encodeDecode(guardCB,source:baseB,stride:w,format:.clut8,destination:dt)}
        try expectInvalid{try engine.encodePIP(guardCB,source:dt,destination:dt,x:0,y:0)}
        try expectInvalid{try engine.encodeMinterm(guardCB,a:ab,b:bb,c:cc,d:ab,count:n,table:255)}
        print("PASS Metal \(device.name): \(pixels) pixels, \(logic) minterm bytes, \(pips) PIP placements, guards")
    }
}
