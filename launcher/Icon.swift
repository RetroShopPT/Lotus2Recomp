import Cocoa
let size=NSSize(width:1024,height:1024)
let image=NSImage(size:size)
image.lockFocus()
NSColor(calibratedRed:0.025,green:0.06,blue:0.08,alpha:1).setFill();NSBezierPath(roundedRect:NSRect(origin:.zero,size:size),xRadius:210,yRadius:210).fill()
let road=NSBezierPath();road.move(to:NSPoint(x:100,y:0));road.line(to:NSPoint(x:490,y:890));road.line(to:NSPoint(x:610,y:890));road.line(to:NSPoint(x:940,y:0));road.close();NSColor(calibratedWhite:0.19,alpha:1).setFill();road.fill()
NSColor.systemMint.setStroke();let line=NSBezierPath();line.move(to:NSPoint(x:370,y:0));line.line(to:NSPoint(x:550,y:890));line.lineWidth=18;line.setLineDash([60,45],count:2,phase:0);line.stroke()
let font=NSFont.systemFont(ofSize:270,weight:.black)
("L2" as NSString).draw(at:NSPoint(x:310,y:320),withAttributes:[.font:font,.foregroundColor:NSColor.white,.strokeColor:NSColor.black,.strokeWidth: -2])
("ULTIMATE" as NSString).draw(at:NSPoint(x:260,y:180),withAttributes:[.font:NSFont.systemFont(ofSize:70,weight:.bold),.foregroundColor:NSColor.systemMint])
image.unlockFocus()
let rep=NSBitmapImageRep(data:image.tiffRepresentation!)!
try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:CommandLine.arguments[1]))
