import Foundation

@main struct InterfaceEngineTest {
    static func main() throws {
        var checks=0
        func verify(_ value: @autoclosure ()->Bool, line: UInt = #line){precondition(value(), "Test line \(line)");checks+=1}
        func invalid(_ expected: InterfaceProfile.ValidationError, _ operation: () throws -> InterfaceProfile){
            do { _ = try operation(); fatalError("Expected rejection: \(expected)") }
            catch let e as InterfaceProfile.ValidationError { verify(e == expected) }
            catch { fatalError("Unexpected error: \(error)") }
        }
        let lotus=LotusInterfaceProfile.make(hybridAvailable:true)
        verify(lotus.gameTitle == "Ultimate Lotus 2")
        verify(lotus.pages.map(\.id) == [5,1,2,3,4,0,6,7,9,8])
        verify(lotus.initialPageID == 5 && lotus.initialTheme == .motorsport)
        verify(lotus.title(for:.motorsport) == "Lotus Motorsport" && lotus.title(for:.classic) == "Classic 1991")
        verify(lotus.modules.map(\.id) == ["cpu","controller","display","audio","chipset","interface"])
        verify(lotus.modules.first?.state == .experimental)
        verify(LotusInterfaceProfile.make(hybridAvailable:false).modules.first?.state == .compatibility)
        for (i,p) in lotus.pages.enumerated(){verify(lotus.shortcut(for:p.id)==String((i+1)%10));verify(lotus.pageID(for:String((i+1)%10))==p.id)}
        let invalidKeys=["", "-1", "11", " 1", "1 ", "+1", "A", "１", "١", "\n", "👾"]
        for k in invalidKeys {verify(lotus.pageID(for:k)==nil)}
        // Independent, fictitious second title proves absence of Lotus dependencies.
        for n in 1...10 {
            let pages=(0..<n).map { InterfacePage(100+17*$0,"Page \($0)","Test") }
            for initial in pages {
                let profile=try InterfaceProfile(gameTitle:"Example game",pages:pages,initialPageID:initial.id)
                verify(profile.title(for:.classic)=="Classic")
                var nav=InterfaceNavigation(profile)
                verify(nav.selectedPage == initial)
                for (i,p) in pages.enumerated(){
                    verify(nav.select(shortcut:String((i+1)%10)));verify(nav.selectedID == p.id)
                    for delta in -40...40 {
                        verify(nav.select(p.id));nav.move(delta)
                        let expected=(i+delta%n+n)%n
                        verify(nav.selectedID==pages[expected].id)
                    }
                    verify(!nav.select(-1));verify(!nav.select(shortcut:"Z"))
                    verify(nav.select(p.id));nav.move(Int.min);verify(nav.selectedID==pages[(i+Int.min%n+n)%n].id)
                    verify(nav.select(p.id));nav.move(Int.max);verify(nav.selectedID==pages[(i+Int.max%n+n)%n].id)
                }
                for digit in 0...9 {
                    let i=digit==0 ? 9:digit-1
                    verify(profile.pageID(for:String(digit)) == (i<n ? pages[i].id:nil))
                }
            }
        }
        let p=InterfacePage(0,"Play","")
        invalid(.emptyTitle){try InterfaceProfile(gameTitle:" \n",pages:[p],initialPageID:0)}
        invalid(.invalidPageCount){try InterfaceProfile(gameTitle:"Example",pages:[],initialPageID:0)}
        invalid(.invalidPageCount){try InterfaceProfile(gameTitle:"Example",pages:(0...10).map{InterfacePage($0,"Page","")},initialPageID:0)}
        invalid(.invalidPage){try InterfaceProfile(gameTitle:"Example",pages:[.init(-1,"A","")],initialPageID:-1)}
        invalid(.invalidPage){try InterfaceProfile(gameTitle:"Example",pages:[.init(0," ","")],initialPageID:0)}
        invalid(.duplicatePage){try InterfaceProfile(gameTitle:"Example",pages:[p,p],initialPageID:0)}
        invalid(.invalidInitialPage){try InterfaceProfile(gameTitle:"Example",pages:[p],initialPageID:1)}
        invalid(.invalidModule){try InterfaceProfile(gameTitle:"Example",pages:[p],initialPageID:0,modules:[.init("","Missing ID","",.candidate)])}
        let m=InterfaceModule("test","Test","",.candidate)
        invalid(.duplicateModule){try InterfaceProfile(gameTitle:"Example",pages:[p],initialPageID:0,modules:[m,m])}
        let suite="InterfaceEngine.Test."+UUID().uuidString
        let defaults=UserDefaults(suiteName:suite)!
        defer { defaults.removePersistentDomain(forName:suite) }
        verify(InterfaceTheme.load(defaults,fallback:.motorsport) == .motorsport)
        defaults.set("unknown",forKey:InterfaceTheme.preferenceKey)
        verify(InterfaceTheme.load(defaults) == .demoscene)
        func lum(_ c:UInt32)->Double {
            let a=[16,8,0].map{shift->Double in
                let x=Double((c>>shift)&255)/255
                return x<=0.04045 ? x/12.92:pow((x+0.055)/1.055,2.4)
            }
            return 0.2126*a[0]+0.7152*a[1]+0.0722*a[2]
        }
        for t in InterfaceTheme.allCases {
            t.save(defaults);verify(InterfaceTheme.load(defaults)==t)
            let palette=t.palette
            for bg in [palette.background,palette.sidebar,palette.selected] {
                for fg in [palette.ink,palette.muted,palette.accent] {
                    let a=lum(bg),b=lum(fg)
                    verify((max(a,b)+0.05)/(min(a,b)+0.05)>=4.5)
                }
            }
        }
        print("PASS: Interface Engine portable navigation, profile validation, ten shortcuts, theme persistence and palette contrast — \(checks) assertions")
    }
}
