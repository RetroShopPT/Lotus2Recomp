import Foundation
@main struct CombinedModelTest {
    static func main() throws {
        try AmigaGameConfiguration.selfTest()
        AmigaControllerRuntime.selfTest()
        precondition(BlissBoxNativeInfo.name(27)=="SNES")
        precondition(BlissBoxNativeInfo.name(255)=="Unknown type")
        precondition(BlissBoxNativeInfo.pressureText(Array(repeating:255,count:12)).contains("R2:255"))
        precondition(BlissBoxNativeInfo.pressureText([])=="Pressure unavailable")
        print("PASS integrated model, controller mapping, CRT tiles (portable), and GPA status formatting")
    }
}
