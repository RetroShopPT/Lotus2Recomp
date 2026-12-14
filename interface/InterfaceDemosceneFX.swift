import Cocoa
import CoreText

// Original host-side artwork. No game graphics, timers or renderer dependencies.
enum InterfaceDemosceneFX {
    static func color(_ rgb:UInt32)->NSColor {
        NSColor(srgbRed:CGFloat((rgb>>16)&255)/255,green:CGFloat((rgb>>8)&255)/255,blue:CGFloat(rgb&255)/255,alpha:1)
    }
    static let copper:[UInt32]=[0x38F1FF,0x327BFF,0x8462FF,0xF04AC4,0xFF846A,0xFFD05A]
    static func gradient(_ context:CGContext,rect:CGRect,colors:[UInt32],locations:[CGFloat]){
        guard colors.count>=2,colors.count==locations.count,
              let gradient=CGGradient(colorsSpace:CGColorSpace(name:CGColorSpace.sRGB),
                                      colors:colors.map{color($0).cgColor} as CFArray,locations:locations) else{return}
        context.drawLinearGradient(gradient,start:CGPoint(x:rect.midX,y:rect.minY),end:CGPoint(x:rect.midX,y:rect.maxY),options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
    }
}

/// A reusable static copper rule. Other themes retain a single accent line.
final class InterfaceCopperRule:NSView {
    var theme=InterfaceTheme.motorsport {didSet{needsDisplay=true}}
    override func draw(_ dirtyRect:NSRect){
        guard bounds.width>0,bounds.height>0,let context=NSGraphicsContext.current?.cgContext else{return}
        context.saveGState();defer{context.restoreGState()}
        context.clip(to:bounds)
        if theme != .demoscene {
            InterfaceDemosceneFX.color(theme.palette.accent).setFill();NSBezierPath(rect:bounds).fill();return
        }
        let colors=InterfaceDemosceneFX.copper
        for (i,rgb) in colors.enumerated(){
            let x=bounds.minX+bounds.width*CGFloat(i)/CGFloat(colors.count)
            let end=bounds.minX+bounds.width*CGFloat(i+1)/CGFloat(colors.count)
            let band=CGRect(x:x,y:bounds.minY,width:end-x,height:bounds.height)
            context.saveGState();context.clip(to:band)
            InterfaceDemosceneFX.gradient(context,rect:band,colors:[0x151736,rgb,0xE2F8FF],locations:[0,0.42,1])
            context.restoreGState()
        }
    }
}

/// A native vector wordmark with a chrome treatment for the Demoscene theme.
/// Glyph outlines use installed system fonts, not bundled artwork or font files.
final class InterfaceChromeWordmark:NSView {
    let title:String
    var theme=InterfaceTheme.motorsport {didSet{needsDisplay=true}}
    var scene=InterfaceDemoScene.stars {didSet{if oldValue != scene{needsDisplay=true}}}
    private let outlines:[CGPath]
    init(_ title:String){
        self.title=title
        let names=["AvenirNext-HeavyItalic","HelveticaNeue-CondensedBlack","AvenirNext-DemiBoldItalic","Menlo-Bold","AvenirNext-HeavyItalic"]
        outlines=names.map{Self.makeOutline(title,fontName:$0)}
        super.init(frame:.zero);setAccessibilityLabel(title)
    }
    private static func makeOutline(_ title:String,fontName:String)->CGPath{
        let nsFont=NSFont(name:fontName,size:42) ?? .systemFont(ofSize:42,weight:.black)
        let font=CTFontCreateWithName(nsFont.fontName as CFString,42,nil)
        let chars=Array(title.utf16)
        var glyphs=[CGGlyph](repeating:0,count:chars.count), advances=[CGSize](repeating:.zero,count:chars.count)
        let path=CGMutablePath()
        if !chars.isEmpty,CTFontGetGlyphsForCharacters(font,chars,&glyphs,chars.count){
            CTFontGetAdvancesForGlyphs(font,.horizontal,glyphs,&advances,glyphs.count)
            var x:CGFloat=0
            for i in glyphs.indices {
                if let p=CTFontCreatePathForGlyph(font,glyphs[i],nil){path.addPath(p,transform:CGAffineTransform(translationX:x,y:0))}
                x += advances[i].width
            }
        }
        return path
    }
    required init?(coder:NSCoder){fatalError("init(coder:) is not supported")}
    override var intrinsicContentSize:NSSize{NSSize(width:268,height:43)}
    override func draw(_ dirtyRect:NSRect){
        guard let context=NSGraphicsContext.current?.cgContext else{return}
        let outline=outlines[theme == .demoscene ? scene.rawValue:0]
        let box=outline.boundingBoxOfPath,area=bounds.insetBy(dx:4,dy:4)
        guard !box.isEmpty,box.width.isFinite,box.height.isFinite,area.width>0,area.height>0 else{return}
        let scale=min(area.width/box.width,area.height/box.height)
        let transform=CGAffineTransform(a:scale,b:0,c:0,d:scale,tx:area.minX-box.minX*scale,ty:area.midY-(box.minY+box.height/2)*scale)
        var t=transform
        guard let path=outline.copy(using:&t) else{return}
        let target=path.boundingBoxOfPath
        context.saveGState();defer{context.restoreGState()}
        if theme != .demoscene{
            context.setFillColor(InterfaceDemosceneFX.color(theme.palette.accent).cgColor);context.addPath(path);context.fillPath();return
        }
        // Dark extrusion, fine violet/cyan contour and a mirrored metal fill.
        context.saveGState();context.translateBy(x:1.5,y:-1.7)
        context.setFillColor(InterfaceDemosceneFX.color(0x29184B).cgColor);context.addPath(path);context.fillPath();context.restoreGState()
        context.saveGState();context.setLineJoin(.round);context.setLineWidth(1.7)
        context.setStrokeColor(InterfaceDemosceneFX.color(scene.accent).cgColor)
        context.setShadow(offset:.zero,blur:4,color:InterfaceDemosceneFX.color(0x29BDFF).withAlphaComponent(0.65).cgColor)
        context.addPath(path);context.strokePath();context.restoreGState()
        context.saveGState();context.addPath(path);context.clip()
        let metals:[[UInt32]]=[
            [0x3577E9,0xD6FCFF,0x78BAFF,0x203D87,0xD3E5FF,0xFFFFFF],
            [0x9A4112,0xFFED88,0xFFBA46,0x793A13,0xFFF0A3,0xFFFFFF],
            [0x7049CC,0xF5E9FF,0xA991FF,0x3B2468,0xE2CCFF,0xFFFFFF],
            [0x922C8E,0xFFD0F0,0xFF83DA,0x5E245A,0xF6D0FF,0xFFFFFF],
            [0x1B9A96,0xD5FFF4,0x79F0C9,0x174C53,0xB4FFEA,0xFFFFFF]]
        InterfaceDemosceneFX.gradient(context,rect:target,colors:metals[scene.rawValue],locations:[0,0.13,0.42,0.49,0.76,1])
        context.restoreGState()
        context.setLineWidth(0.35);context.setStrokeColor(InterfaceDemosceneFX.color(0xF2E6FF).cgColor);context.addPath(path);context.strokePath()
    }
}
