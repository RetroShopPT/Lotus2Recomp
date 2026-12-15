import Foundation
import Cocoa

// Original procedural phosphor-pattern approximations, not measured profiles
// of particular CRT models. Values are stable for settings and CLI use.
enum CRTMask: Int, CaseIterable {
    case original=0, off, rgb, bgr, fine, slot, dot, delta, arcade, mono, wideGrille, fineSlot, cluster, neutralGrid
    case rgbSlot, bgrSlot, roundDot, horizontal
    var name:String {
        ["Original","Off","RGB Grille","BGR Grille","PVM Fine","Slot Mask","Dot Mask","Delta Triad","Arcade Coarse","Mono Matrix","Wide Grille","Fine Slot","Triad Cluster","Neutral Grid","RGB Slots","BGR Slots","Round Dots","Horizontal Lines"][rawValue]
    }
    var key:String {
        ["original","off","rgb","bgr","fine","slot","dot","delta","arcade","mono","wide-grille","fine-slot","cluster","neutral-grid","rgb-slots","bgr-slots","round-dots","horizontal-lines"][rawValue]
    }
    var detail:String {
        ["Preserves the original Picture filter's built-in mask, unchanged.",
         "No phosphor mask. Scanlines, beam and vignette remain independent.",
         "Vertical red, green and blue aperture-grille phosphors.",
         "Reversed blue, green and red aperture grille.",
         "Fine, restrained grille with a subtle periodic horizontal damper.",
         "Staggered vertical slots with dark separators.",
         "Separated RGB phosphor dots on a rectangular lattice.",
         "Staggered RGB dot triads with alternating row offsets.",
         "Large phosphor blocks with pronounced horizontal slot gaps.",
         "Neutral monochrome lattice, without colored fringes.",
         "Two-pixel RGB phosphors with a subtle periodic damper.",
         "Fine staggered RGB slots with horizontal separators.",
         "Grouped RGB phosphors with alternating triad gaps.",
         "Neutral fine grid with no color modulation.",
         "Two-pixel RGB slots with staggered horizontal separators.",
         "Mirrored BGR slots with the same phosphor area and brightness.",
         "Rounded phosphor dots staggered by half a triad on alternating rows.",
         "Two bright rows and one dark row with neutral color."][rawValue]
    }
    static let tileSize=24
    // A small periodic, color-balanced tile. All periods divide 24.
    // Quantization is intentional: GPU and enlarged swatches use this
    // very same RGB8 tile. No proprietary shader or mask bitmap.
    func cell(_ x:Int,_ y:Int)->SIMD3<UInt8>{
        var channel=0,low:UInt8=52,level:UInt8=255
        switch self{
        case .original:return SIMD3(x%3==0 ? 255:240,x%3==1 ? 255:240,x%3==2 ? 255:240)
        case .off:return SIMD3(repeating:255)
        case .rgb:channel=x%3
        case .bgr:channel=2-x%3
        case .fine:channel=x%3;low=126;if y%24==23{level=210}
        case .slot:channel=(x+(y/4)%2)%3;if y%4==3{level=104;low=36}
        case .dot:channel=(x/2)%3;if x%2==1 || y%3==2{level=92;low=38}
        case .delta:
            let shifted=x+((y/2)%2)*3
            channel=(shifted/2)%3
            if shifted%2==1 || y%2==1{level=106;low=36}
        case .arcade:channel=(x/2+(y/4)%2)%3;if y%4==3{level=76;low=30}else{low=66}
        case .mono:
            return SIMD3(repeating:(x+y/2)%2==0 && y%3 != 2 ? 255:118)
        case .wideGrille:
            channel=(x/2)%3;low=90;if y%12==11{level=190}
        case .fineSlot:
            channel=(x+(y/3)%2)%3;low=82;if y%3==2{level=100;low=42}
        case .cluster:
            channel=((x+((y/2)%2)*3)/2)%3;low=66;if x%2==1 && y%2==1{level=112;low=35}
        case .rgbSlot, .bgrSlot:
            let slot = (x / 2) % 3
            channel = self == .rgbSlot ? slot : 2 - slot
            low = 92
            if (y + ((x / 6) % 2) * 3) % 6 == 5 { level = 118; low = 48 }
        case .roundDot:
            let u = (x + (y / 4 % 2) * 6) % 12
            channel = u / 4
            let edgeX = u % 4 == 0 || u % 4 == 3
            let edgeY = y % 4 == 0 || y % 4 == 3
            level = edgeX && edgeY ? 58 : (edgeX || edgeY ? 184 : 255)
            low = min(78, level)
        case .horizontal:
            return SIMD3(repeating: y % 3 == 2 ? 110 : 255)
        case .neutralGrid:
            return SIMD3(repeating:x%4==3 || y%4==3 ? 136:255)
        }
        var c=SIMD3<UInt8>(repeating:low);c[channel]=level;return c
    }
    var tileRGBA:[UInt8]{
        var data=[UInt8]();data.reserveCapacity(Self.tileSize*Self.tileSize*4)
        for y in 0..<Self.tileSize{for x in 0..<Self.tileSize{
            let c=cell(x,y);data += [c.x,c.y,c.z,255]
        }}
        return data
    }
    private static let averages:[Float]=allCases.map{mode in
        let d=mode.tileRGBA;var sum=0
        for i in stride(from:0,to:d.count,by:4){sum+=Int(d[i])+Int(d[i+1])+Int(d[i+2])}
        return Float(sum)/Float(tileSize*tileSize*3*255)
    }
    var average:Float{Self.averages[rawValue]}
    static func pitch(_ requested:Int,scale:Double)->Int{
        if (1...3).contains(requested){return requested}
        return scale>=6 ? 3:scale>=3.5 ? 2:1
    }
    // Reference mask modulation. Brightness compensation is intentionally
    // capped at 1.2x; it mitigates darkening, not a promise of exact luminance.
    func modulation(x:Int,y:Int,pitch:Int,strength:Float,compensation:Bool)->SIMD3<Float>{
        let c=cell((x/max(1,pitch))%Self.tileSize,(y/max(1,pitch))%Self.tileSize)
        let v=SIMD3(Float(c.x),Float(c.y),Float(c.z))/255
        let amount=max(0,min(1,strength))
        let gain:Float=compensation ? min(1.2,1/max(0.01,1-amount*(1-average))):1
        return (SIMD3(repeating:1-amount)+v*amount)*gain
    }
    func swatch(strength:Double,pitch:Int,compensation:Bool)->NSImage{
        // Magnified explanatory sample, not the live framebuffer.
        let width=100,height=40
        let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:width,pixelsHigh:height,bitsPerSample:8,samplesPerPixel:3,hasAlpha:false,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:width*3,bitsPerPixel:24)!
        let ptr=rep.bitmapData!
        // Gray ramp with a few saturated swatches, visible even at fine pitch.
        let amount:Float=rawValue==0 ? 1:rawValue==1 ? 0:Float(strength)
        let gain:Float=compensation && rawValue>1 ? min(1.2,1/max(0.01,1-amount*(1-average))):1
        let p=max(2,pitch*2)
        for y in 0..<height{for x in 0..<width{
            let c=cell((x/p)%Self.tileSize,(y/p)%Self.tileSize)
            let base:SIMD3<Float>
            if y<height*2/3 {base=SIMD3(repeating:0.64+0.22*Float(x)/Float(width))}
            else{base=[SIMD3<Float>(0.95,0.28,0.28),SIMD3<Float>(0.30,0.92,0.30),SIMD3<Float>(0.24,0.42,0.96),SIMD3<Float>(0.94,0.90,0.38)][min(3,x*4/width)]}
            for k in 0..<3{
                let m=(1-amount+amount*Float(c[k])/255)*gain
                ptr[(y*width+x)*3+k]=UInt8((max(0,min(1,base[k]*m))*255).rounded())
            }
        }}
        let image=NSImage(size:NSSize(width:width,height:height));image.addRepresentation(rep);return image
    }
    static func selfTest(){
        precondition(allCases.count==18)
        for mode in allCases{
            let tile=mode.tileRGBA
            precondition(tile.count==24*24*4)
            let sums=(0..<3).map{k in stride(from:k,to:tile.count,by:4).reduce(0){$0+Int(tile[$1])}}
            precondition(sums[0]==sums[1] && sums[1]==sums[2])
            precondition(mode.modulation(x:3,y:7,pitch:1,strength:0,compensation:true)==SIMD3<Float>(repeating:1))
            precondition(mode.swatch(strength:0.55,pitch:1,compensation:true).isValid)
        }
        precondition(pitch(0,scale:2)==1 && pitch(0,scale:4)==2 && pitch(0,scale:6)==3)
        precondition(pitch(2,scale:8)==2)
        print("PASS: eighteen procedural mask tiles, neutral RGB averages, swatches, zero strength and pitch policy")
    }
}
