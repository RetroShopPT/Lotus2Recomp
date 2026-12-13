import Cocoa

// Original Amiga-inspired chrome; the game's Metal pixels are not modified.
enum AmigaDemosceneTheme {
    static let background=NSColor(srgbRed:0.035,green:0.043,blue:0.080,alpha:1)
    static let cyan=NSColor(srgbRed:0.30,green:0.94,blue:1,alpha:1)
    static let pink=NSColor(srgbRed:1,green:0.32,blue:0.65,alpha:1)
    static let ink=NSColor(srgbRed:0.88,green:0.91,blue:0.98,alpha:1)
    static let muted=NSColor(srgbRed:0.64,green:0.72,blue:0.85,alpha:1)
    static func apply(_ window:NSWindow){
        window.appearance=NSAppearance(named:.darkAqua)
        window.backgroundColor=background
        window.titlebarAppearsTransparent=true
    }
    static func heading(_ field:NSTextField,size:CGFloat=23){
        field.font=NSFont.monospacedSystemFont(ofSize:size,weight:.heavy)
        field.textColor=cyan
    }
    static func eyebrow(_ field:NSTextField){
        field.font=NSFont.monospacedSystemFont(ofSize:11,weight:.semibold)
        field.textColor=pink
    }
    static func rule()->NSView{
        let v=AmigaCopperRule()
        v.heightAnchor.constraint(equalToConstant:5).isActive=true
        return v
    }
}
private final class AmigaCopperRule:NSView {
    override func draw(_ dirtyRect:NSRect){
        let colors=[AmigaDemosceneTheme.cyan,NSColor(srgbRed:0.29,green:0.34,blue:0.91,alpha:1),AmigaDemosceneTheme.pink,NSColor(srgbRed:1,green:0.68,blue:0.27,alpha:1)]
        for (i,c) in colors.enumerated(){
            c.setFill()
            NSBezierPath(rect:NSRect(x:CGFloat(i)*bounds.width/4,y:0,width:bounds.width/4+0.5,height:bounds.height)).fill()
        }
    }
}
