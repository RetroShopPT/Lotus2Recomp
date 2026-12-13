import Cocoa
// Original vector artwork. Generates the complete macOS iconset without
// proprietary screenshots, logos, external fonts or game assets.
guard CommandLine.arguments.count==2 else{exit(2)}
let directory=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
func color(_ r:CGFloat,_ g:CGFloat,_ b:CGFloat)->NSColor{NSColor(srgbRed:r,green:g,blue:b,alpha:1)}
func image(_ n:Int)->Data {
    let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    NSGraphicsContext.saveGraphicsState()
    let ctx=NSGraphicsContext(bitmapImageRep:rep)!;NSGraphicsContext.current=ctx
    ctx.cgContext.clear(CGRect(x:0,y:0,width:n,height:n))
    ctx.cgContext.scaleBy(x:CGFloat(n)/1024,y:CGFloat(n)/1024)
    let tile=NSBezierPath(roundedRect:NSRect(x:64,y:64,width:896,height:896),xRadius:192,yRadius:192)
    NSGradient(starting:color(0.13,0.10,0.30),ending:color(0.025,0.035,0.09))!.draw(in:tile,angle:90)
    tile.addClip()
    // Copper-style sunset and a perspective road.
    for i in 0..<8{
        let c=CGFloat(i)/7
        color(1,0.28+c*0.36,0.60-c*0.28).setFill()
        NSBezierPath(rect:NSRect(x:128,y:580+CGFloat(i)*35,width:768,height:22)).fill()
    }
    func poly(_ pts:[(CGFloat,CGFloat)],_ c:NSColor){
        let p=NSBezierPath();p.move(to:NSPoint(x:pts[0].0,y:pts[0].1))
        for pt in pts.dropFirst(){p.line(to:NSPoint(x:pt.0,y:pt.1))}
        p.close();c.setFill();p.fill()
    }
    poly([(106,64),(922,64),(590,571),(434,571)],color(0.075,0.085,0.15))
    poly([(138,64),(173,64),(450,571),(434,571)],color(0.30,0.94,1))
    poly([(851,64),(886,64),(590,571),(574,571)],color(0.30,0.94,1))
    for (y,width,height) in [(118,66,100),(270,40,67),(384,24,44),(464,13,28)]{
        color(0.92,0.94,1).setFill()
        NSBezierPath(rect:NSRect(x:512-width/2,y:y,width:width,height:height)).fill()
    }
    // Pixel-inspired rear of a generic sports car, no real manufacturer marks.
    poly([(280,298),(744,298),(711,390),(646,455),(378,455),(313,390)],color(0.96,0.15,0.39))
    poly([(376,421),(648,421),(611,487),(413,487)],color(0.11,0.18,0.30))
    color(0.34,0.94,1).setFill();NSBezierPath(rect:NSRect(x:420,y:445,width:184,height:23)).fill()
    color(0.06,0.07,0.11).setFill()
    for x in [282,650]{NSBezierPath(roundedRect:NSRect(x:x,y:249,width:92,height:95),xRadius:13,yRadius:13).fill()}
    for x in [316,594]{color(1,0.76,0.28).setFill();NSBezierPath(rect:NSRect(x:x,y:334,width:114,height:30)).fill()}
    color(0.06,0.07,0.11).setFill();NSBezierPath(rect:NSRect(x:400,y:290,width:224,height:24)).fill()
    let attrs:[NSAttributedString.Key:Any]=[.font:NSFont.monospacedSystemFont(ofSize:118,weight:.black),.foregroundColor:color(0.91,0.99,1)]
    let label=NSAttributedString(string:"L2",attributes:attrs);let size=label.size()
    label.draw(at:NSPoint(x:512-size.width/2,y:744))
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using:.png,properties:[:])!
}
for n in [16,32,128,256,512]{
    try image(n).write(to:directory.appendingPathComponent("icon_\(n)x\(n).png"))
    try image(n*2).write(to:directory.appendingPathComponent("icon_\(n)x\(n)@2x.png"))
}
