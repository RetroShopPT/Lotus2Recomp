import Foundation

@main struct InterfaceQuickMenuTest {
    static func main() {
        var checks=0
        func verify(_ value:@autoclosure ()->Bool,line:UInt=#line){precondition(value(),"Quick menu test line \(line)");checks+=1}
        let t=InterfaceQuickRow("toggle","Toggle",.toggle(false))
        let p=InterfaceQuickRow("level","Volume",.percent(0.42))
        let c=InterfaceQuickRow("choice","Picture",.choice(["A","B","C"],1))
        verify(InterfaceQuickMenu([])==nil)
        verify(InterfaceQuickMenu([t,t])==nil)
        verify(InterfaceQuickMenu([.init("", "A",.toggle(true))])==nil)
        verify(InterfaceQuickMenu([.init("x", "  ",.toggle(true))])==nil)
        for v in [Double.nan,.infinity,-.infinity,-0.01,1.01]{verify(InterfaceQuickMenu([.init("p","Percent",.percent(v))])==nil)}
        for options in [[],[""],["  "],Array(repeating:"A",count:33)]{verify(InterfaceQuickMenu([.init("p","Choice",.choice(options,0))])==nil)}
        verify(InterfaceQuickMenu([.init("p","Choice",.choice(["a"],-1))])==nil)
        verify(InterfaceQuickMenu([.init("p","Choice",.choice(["a"],1))])==nil)
        for n in 1...16 {
            let rows=(0..<n).map{InterfaceQuickRow("\($0)","Option \($0)",.toggle(false))}
            var menu=InterfaceQuickMenu(rows)!
            for i in 0..<(n+2){for delta in Array(-36...36)+[Int.min,Int.max]{
                verify(menu.select(i));menu.move(delta)
                verify(menu.focus==(i+delta%(n+2)+(n+2))%(n+2));verify(!menu.dirty)
            }}
            verify(!menu.select(Int.max) && !menu.select(Int.min))
            verify(menu.select(menu.applyIndex));verify(menu.handle(.left) == .none);verify(menu.handle(.confirm) == .apply)
            verify(menu.select(menu.cancelIndex));verify(menu.handle(.right) == .none);verify(menu.handle(.confirm) == .cancel)
        }
        var m=InterfaceQuickMenu([t,p,c])!
        verify(!m.dirty && m.changedRows.isEmpty)
        verify(m.handle(.left) == .none && m.handle(.right) == .changed)
        verify(m.rows[0].value == .toggle(true) && m.dirty)
        verify(m.handle(.confirm) == .changed && !m.dirty)
        verify(m.select(1));verify(m.rows[1].value == .percent(0.42));verify(m.handle(.right) == .changed && m.rows[1].value == .percent(0.47))
        verify(m.handle(.left) == .changed && !m.dirty)
        for _ in 0..<40{_=m.handle(.left)};verify(m.rows[1].value == .percent(0))
        for _ in 0..<40{_=m.handle(.right)};verify(m.rows[1].value == .percent(1));verify(m.handle(.right) == .none)
        verify(m.select(2));verify(m.handle(.right) == .changed && m.rows[2].value == .choice(["A","B","C"],2))
        verify(m.handle(.right) == .none);verify(m.handle(.confirm) == .changed && m.rows[2].value == .choice(["A","B","C"],0))
        verify(m.handle(.left) == .none);verify(m.handle(.back) == .cancel)
        for paused in [false,true] {for allowed in [false,true]{
            var session=InterfaceOverlaySession(alreadyPaused:paused)
            verify(session.shouldPause == !paused);verify(session.finish(allowResume:allowed) == (!paused && allowed));verify(!session.finish(allowResume:true))
        }}
        // Real Lotus adapter: all settings except the twelve explicit host fields
        // must survive byte-for-byte, including optional and restart settings.
        for engine in AmigaCPUEngine.allCases {for video in AmigaVideoStandard.allCases {for active in AmigaVideoStandard.allCases {
            for soft in [nil,false,true] as [Bool?] {for motion in [nil,false,true] as [Bool?] {
                var original=AmigaGameConfiguration();original.engine=engine;original.selectVideo(video)
                original.volume=0.42;original.intensity=0.37;original.classicHID=true;original.swapPorts=true;original.fireButton=4
                original.softPicture=soft;original.smoothMotion=motion;original.promotionEnhanced=true;original.maskStrength=0.73;original.maskPitch=2;original.maskCompensation=false
                // Deliberately use non-default D5/D6 and launch-only D7 values.
                var options=DisplayEngineOptions.standard;options.scaleFilter = .lanczos3;options.integerScaling=true
                options.exactTextureReuse=true;options.texturePool=true;options.neonCompare=true
                options.queueDepth=1;options.adaptiveQueue=true;options.telemetry=true
                options.vignette=0.25;options.cornerRadius=0.1;options.adaptiveQuality=true
                options.optimizedSampling=true;options.phosphorGlow=0.3
                options.d7EDR=true;options.d7Bloom=0.45;options.d7Radius=4;options.d7Motion=true;options.d7Pacing=true
                original.displayEngine=options
                var profiles=CRTProfileLibrary();verify(profiles.save(name:"Fusion test",profile:CRTProfile.capture(original)))
                original.crtProfiles=profiles
                let adapter=LotusQuickSettings(configuration:original,activeVideo:active,pictureNames:[])
                verify(adapter.menu.rows.count==12)
                verify(adapter.applying(adapter.menu,to:original)==original)
                verify(adapter.menu.rows[5].value == .toggle(original.motionEnabled(for:active)))
                for i in 0..<12 {for action in [InterfaceCommand.left,.right,.confirm] {
                    var draft=adapter.menu;verify(draft.select(i));let result=draft.handle(action)
                    let changed=adapter.applying(draft,to:original)!
                    var expected=original
                    if result == .changed {
                        let row=draft.rows[i]
                        switch (row.id,row.value){
                        case let ("picture",.choice(_,v)):expected.displayMode=v
                        case let ("intensity",.percent(v)):expected.intensity=v
                        case let ("mask",.choice(_,v)):expected.shadowMask=v
                        case let ("aspect",.toggle(v)):expected.aspect43=v
                        case let ("soft",.toggle(v)):expected.softPicture=v
                        case let ("motion",.toggle(v)):expected.smoothMotion=v
                        case let ("fps",.choice(_,v)):expected.presentationFPS=AmigaGameConfiguration.frameRates[v]
                        case let ("counter",.toggle(v)):expected.showFPS=v
                        case let ("filter",.choice(_,v)):var o=expected.displayOptions;o.scaleFilter=DisplayScaleFilter(rawValue:v)!;expected.displayEngine=o
                        case let ("integer",.toggle(v)):var o=expected.displayOptions;o.integerScaling=v;expected.displayEngine=o
                        case let ("volume",.percent(v)):expected.volume=v
                        case let ("mute",.toggle(v)):expected.muted=v
                        default:preconditionFailure("unexpected row")
                        }
                    }
                    verify(changed==expected);verify(changed.engine==engine && changed.video==video && changed.classicHID && changed.swapPorts && changed.fireButton==4)
                    var stale=original;stale.volume=0.17;verify(adapter.applying(draft,to:stale)==nil)
                    // A change elsewhere in Display Studio invalidates a draft too.
                    stale=original;stale.displayEngine?.d7Pacing=false;verify(adapter.applying(draft,to:stale)==nil)
                    verify(changed.crtProfiles==original.crtProfiles)
                    verify(changed.displayOptions.d7EDR && changed.displayOptions.d7Bloom==0.45 && changed.displayOptions.d7Radius==4 && changed.displayOptions.d7Motion && changed.displayOptions.d7Pacing)

                }}
                verify(adapter.applying(InterfaceQuickMenu([t])!,to:original)==nil)
            }}
        }}}
        for mask in CRTMask.allCases {
            var original=AmigaGameConfiguration();original.shadowMask=mask.rawValue
            let adapter=LotusQuickSettings(configuration:original,activeVideo:.pal,pictureNames:[])
            verify(adapter.menu.rows[2].value == .choice(CRTMask.allCases.map(\.name),mask.rawValue))
            verify(adapter.applying(adapter.menu,to:original)==original)
        }
        // Old preferences stay nil until a new field is actually edited.
        for filter in DisplayScaleFilter.allCases {
            var original=AmigaGameConfiguration();var opts=DisplayEngineOptions.standard;opts.scaleFilter=filter
            original.displayEngine=filter == .legacy ? nil:opts
            let adapter=LotusQuickSettings(configuration:original,activeVideo:.pal,pictureNames:[])
            verify(adapter.applying(adapter.menu,to:original)==original)
            var draft=adapter.menu;verify(draft.select(8));verify(draft.handle(.confirm) == .changed)
            let applied=adapter.applying(draft,to:original)!
            verify(applied.displayOptions.scaleFilter.rawValue==(filter.rawValue+1)%DisplayScaleFilter.allCases.count)
            var integerDraft=adapter.menu;verify(integerDraft.select(9));verify(integerDraft.handle(.confirm) == .changed)
            verify(adapter.applying(integerDraft,to:original)?.displayOptions.integerScaling==true)
        }
        print("PASS: Quick Settings menu, bounded navigation, transactional settings, stale-draft rejection, pause ownership and host-only adapter — \(checks) assertions")
    }
}
