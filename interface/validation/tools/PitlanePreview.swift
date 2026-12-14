import Cocoa
@main struct LotusPitlanePreview {
    static func main() throws {
        _ = NSApplication.shared
        let size=NSSize(width:1120,height:600)
        let window=NSWindow(contentRect:NSRect(origin:.zero,size:size),styleMask:[.titled],backing:.buffered,defer:false)
        AmigaDemosceneTheme.apply(window)
        let root=NSView(frame:NSRect(origin:.zero,size:size));window.contentView=root
        let game=NSView();game.wantsLayer=true;game.layer?.backgroundColor=NSColor.black.cgColor
        let b=[LotusPitlaneChrome.button("Interface Studio",symbol:"slider.horizontal.3",target:nil,action:nil),LotusPitlaneChrome.button("Quick Settings",symbol:"gearshape",target:nil,action:nil),LotusPitlaneChrome.button("Dashboard",symbol:"gauge.with.dots.needle.67percent",target:nil,action:nil),LotusPitlaneChrome.button("Pause",symbol:"pause.fill",target:nil,action:nil),LotusPitlaneChrome.button("Full Screen",symbol:"arrow.up.left.and.arrow.down.right",target:nil,action:nil)]
        let c=LotusPitlaneChrome(root:root,theme:.demoscene,build:"0.27 Hybrid — D9 Qualification  ·  ARM64 / METAL",backendTitle:"NEO68K / HYBRID  ·  PAL",buttons:b,pause:b[3])
        if CommandLine.arguments.count>2,let index=Int(CommandLine.arguments[2]),let scene=InterfaceDemoScene(rawValue:index){c.previewDemo(scene:scene,phase:3.0)}
        c.status.stringValue="Running  ·  1 controller  ·  Audio on";c.picture.stringValue="NeoGeo CRT"
        for v in [c.header,c.toolbar,game,c.footer]{v.translatesAutoresizingMaskIntoConstraints=false;root.addSubview(v)}
        NSLayoutConstraint.activate(LotusPitlaneChrome.constraints(root:root,game:game,chrome:c))
        let hud=NSTextField(labelWithString:LotusPitlaneChrome.rateText(120,50));c.styleHUD(hud)
        let fixture=NSTextField(labelWithString:"NATIVE APPKIT PREVIEW  /  GAME AREA + SAMPLE HUD VALUES")
        fixture.textColor=NSColor(white:0.35,alpha:1);fixture.font=NSFont.monospacedSystemFont(ofSize:11,weight:.medium)
        for v in [hud,fixture]{v.translatesAutoresizingMaskIntoConstraints=false;game.addSubview(v)}
        NSLayoutConstraint.activate([hud.topAnchor.constraint(equalTo:game.topAnchor,constant:9),hud.trailingAnchor.constraint(equalTo:game.trailingAnchor,constant:-9),hud.heightAnchor.constraint(equalToConstant:22),fixture.centerXAnchor.constraint(equalTo:game.centerXAnchor),fixture.centerYAnchor.constraint(equalTo:game.centerYAnchor)])
        root.layoutSubtreeIfNeeded();root.displayIfNeeded()
        guard let rep=root.bitmapImageRepForCachingDisplay(in:root.bounds) else{fatalError("No bitmap")}
        root.cacheDisplay(in:root.bounds,to:rep)
        guard let png=rep.representation(using:.png,properties:[:]) else{fatalError("No PNG")}
        try png.write(to:URL(fileURLWithPath:CommandLine.arguments[1]),options:.atomic)
        print("PREVIEW",rep.pixelsWide,rep.pixelsHigh,png.count)
    }
}
