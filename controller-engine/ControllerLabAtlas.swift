// Controller Lab atlas viewer. The original source ROM remains external.
// The family guide is explicit, never proof of a physical device identity.
import Foundation

struct AmigaControllerAtlas: Decodable {
    struct Art: Decodable {
        let art_id:Int
        let name:String
        let image:String
        let canonical_controls:[Int]
        let idle_palette:[Int]
        let indexed_texels:Data
        let palette:[String]?
        let auto_ids:[Int]?
    }
    let schema_version:Int
    let width:Int
    let height:Int
    let arts:[Art]
    static func decode(_ data:Data)throws->Self {
        guard data.count <= 4_000_000 else{throw CocoaError(.fileReadCorruptFile)}
        let a=try JSONDecoder().decode(Self.self,from:data)
        guard a.schema_version==1,a.width==160,a.height==64,(1...96).contains(a.arts.count) else{throw CocoaError(.fileReadCorruptFile)}
        for (i,v) in a.arts.enumerated(){
            if let palette=v.palette {
                guard palette.count==8,palette.allSatisfy({$0.utf8.count==6 && UInt32($0,radix:16) != nil}) else{throw CocoaError(.fileReadCorruptFile)}
            }
            guard v.art_id==i,v.name.count<=160,v.image==String(format:"art-%02d.png",i),
                  v.canonical_controls.count==24,v.canonical_controls.allSatisfy({(0...32).contains($0)}),
                  v.idle_palette.count==24,v.idle_palette.allSatisfy({(0...7).contains($0)}),
                  v.indexed_texels.count==a.width*a.height,v.indexed_texels.allSatisfy({$0<32}) else{throw CocoaError(.fileReadCorruptFile)}
        }
        return a
    }
    /// Original palette and per-zone idle colors; cyan only on learned zones.
    static func rgba(_ art:Art,lit:Set<Int>,preview:Int?=nil)->Data? {
        guard let raw=art.palette,raw.count==8,art.idle_palette.count==24,art.canonical_controls.count==24,art.indexed_texels.count==160*64 else{return nil}
        let colors=raw.compactMap{UInt32($0,radix:16)}
        guard colors.count==8,colors.allSatisfy({$0<=0xffffff}),art.idle_palette.allSatisfy({(0...7).contains($0)}) else{return nil}
        func color(_ v:UInt32)->[UInt8]{[UInt8((v>>16)&255),UInt8((v>>8)&255),UInt8(v&255),255]}
        let palette=colors.map(color)
        var lookup:[[UInt8]]=[[0,0,0,0]]+Array(palette.dropFirst())
        for zone in 0..<24 {
            let idle=palette[art.idle_palette[zone]]
            if art.canonical_controls[zone]==32 {lookup.append(idle)}
            else if lit.contains(zone){lookup.append([89,216,219,255])}
            else if preview==zone{lookup.append([255,192,125,255])}
            else{lookup.append(idle)}
        }
        var pixels=Data();pixels.reserveCapacity(160*64*4)
        for v in art.indexed_texels {guard v<32 else{return nil};pixels.append(contentsOf:lookup[Int(v)])}
        return pixels
    }
    static func selfTest()throws {
        let texels=Data(repeating:0,count:160*64).base64EncodedString()
        let art:[String:Any]=["art_id":0,"name":"RAW","image":"art-00.png","canonical_controls":[Int](repeating:32,count:24),"idle_palette":[Int](repeating:7,count:24),"indexed_texels":texels]
        func fixture(_ art:[String:Any])throws->Data{try JSONSerialization.data(withJSONObject:["schema_version":1,"width":160,"height":64,"arts":[art]])}
        let a=try decode(fixture(art));precondition(a.arts.count==1 && a.arts[0].indexed_texels.count==10240)
        var bad=art;bad["image"]="../escape.png"
        do{_=try decode(fixture(bad));preconditionFailure("Unsafe path accepted")}catch{}
        bad=art;bad["indexed_texels"]=Data(repeating:32,count:10240).base64EncodedString()
        do{_=try decode(fixture(bad));preconditionFailure("Invalid pixel accepted")}catch{}
        print("PASS: Controller Lab atlas schema, validated paths and indexed pixels")
    }
}
