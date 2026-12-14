import Foundation

@main struct InterfaceDashboardTest {
    static func main() throws {
        var checks=0
        func verify(_ value: @autoclosure ()->Bool, line: UInt = #line){precondition(value(), "Test line \(line)");checks+=1}
        func invalid(_ expected: InterfaceDashboard.ValidationError, _ operation: () throws -> InterfaceDashboard) {
            do { _ = try operation(); fatalError("Expected rejection: \(expected)") }
            catch let e as InterfaceDashboard.ValidationError { verify(e == expected) }
            catch { fatalError("Unexpected error: \(error)") }
        }
        for hybrid in [false,true] {
            let profile=LotusInterfaceProfile.make(hybridAvailable:hybrid)
            let observed=InterfaceReading("Guest fields","1234",.snapshot)
            let chosen=InterfaceReading("Next timing","PAL",.setting)
            let dashboard=try InterfaceDashboard(profile:profile,destinations:LotusInterfaceProfile.dashboardDestinations,readings:["chipset":[observed,chosen]])
            verify(dashboard.rows.map(\.module)==profile.modules)
            verify(dashboard.rows.map{$0.destination?.id} == [0,4,1,3,1,5])
            verify(dashboard.rows[4].readings == [observed,chosen])
            verify(dashboard.rows[0].readings.isEmpty)
            verify(dashboard.rows[0].module.state == (hybrid ? .experimental:.compatibility))
            verify(profile.pageID(for:"0")==8)
            verify(profile.pages.last?.title=="Engine Dashboard")
            for row in dashboard.rows {var nav=InterfaceNavigation(profile);verify(nav.select(row.destination!.id));verify(nav.selectedPage==row.destination!)}
            invalid(.unknownModule){try InterfaceDashboard(profile:profile,destinations:["unknown":0])}
            invalid(.unknownModule){try InterfaceDashboard(profile:profile,readings:["unknown":[observed]])}
            invalid(.unknownPage){try InterfaceDashboard(profile:profile,destinations:["cpu":999])}
            invalid(.invalidReading){try InterfaceDashboard(profile:profile,readings:["cpu":[.init("  ","x",.snapshot)]])}
            invalid(.invalidReading){try InterfaceDashboard(profile:profile,readings:["cpu":(0..<13).map{.init("\($0)","x",.snapshot)}])}
            invalid(.duplicateReading){try InterfaceDashboard(profile:profile,readings:["cpu":[.init("value","x",.snapshot),.init("value ","y",.setting)]])}
        }
        let blank=InterfaceReading("Unmeasured",nil,.snapshot)
        verify(blank.origin == .unavailable && blank.value == "—")
        verify(InterfaceReading("Value"," \n",.setting).origin == .unavailable)
        verify(InterfaceReading("Value","999",.unavailable).value == "—")
        verify(InterfaceReading("Value","  hello  ",.setting).value == "hello")
        verify(InterfaceReading("Actual","100",.snapshot).text.contains("[At entry]"))
        verify(InterfaceReading("Choice","Auto",.setting).text.contains("[Setting]"))
        // Freshness and invalid numeric/clock input; zero is a measured value, not missing.
        let values:[Double?]=[nil,-1,0,50,120,.nan,.infinity,-.infinity]
        let stamps:[Double?]=[nil,-1,0,1,2,3,4,5,6,.nan,.infinity,-.infinity]
        let times:[Double]=[-1,0,1,2,3,4,5,6,9,Double.greatestFiniteMagnitude,.nan,.infinity,-.infinity]
        let ages:[Double]=[-1,0,1,3,.nan,.infinity,-.infinity]
        for value in values {for stamp in stamps {for now in times {for age in ages {
            let r=InterfaceReading.rate("Rate",value,unit:"Hz",sampledAt:stamp,now:now,maximumAge:age)
            let valid=value.map{$0.isFinite && $0>=0}==true && stamp.map{$0.isFinite && $0>=0 && now >= $0 && now-$0<=age}==true && now.isFinite && age.isFinite && age>=0
            verify((r.origin == .snapshot)==valid)
            verify(valid ? r.value.hasSuffix(" Hz") : r.value=="—")
        }}}}
        verify(InterfaceReading.rate("Rate",0,unit:"Hz",sampledAt:1,now:1).value=="0.0 Hz")
        verify(InterfaceReading.rate("Rate",50,unit:"Hz",sampledAt:1,now:4).origin == .snapshot)
        verify(InterfaceReading.rate("Rate",50,unit:"Hz",sampledAt:1,now:4.001).origin == .unavailable)
        // Independent profile and no-data fallback without fabricated metrics or routes.
        let independent=try InterfaceProfile(gameTitle:"Example",pages:[.init(100,"Play","")],initialPageID:100,modules:[.init("a","Module A","",.notIntegrated)])
        let missing=try InterfaceDashboard(profile:independent)
        verify(missing.rows.count==1 && missing.rows[0].readings.isEmpty && missing.rows[0].destination==nil)
        verify(missing.rows[0].module.state == .notIntegrated)
        let other=try InterfaceDashboard(profile:independent,destinations:["a":100],readings:["a":[.init("Version","Experimental",.setting)]])
        verify(other.rows[0].destination?.id==100 && other.rows[0].readings.first?.origin == .setting)
        print("PASS: Engine Dashboard profile routes, source/setting/snapshot distinction, freshness and missing readings — \(checks) assertions")
    }
}
