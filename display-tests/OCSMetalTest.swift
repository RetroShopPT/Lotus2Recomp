import Foundation

// Standalone synthetic OCS renderer qualification. No game data or app install.
@main struct OCSMetalTest {
    static func main() throws {try Presenter().selfTest()}
}
