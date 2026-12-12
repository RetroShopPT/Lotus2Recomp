import Foundation
@main struct PresentationTest {
    static func main() throws {
        Controls.selfTest()
        try Presenter().selfTest()
    }
}
