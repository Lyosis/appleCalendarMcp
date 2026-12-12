import Foundation
import KalendsSetup
import Testing

/// The agent and the client configuration are bound to the bundle's path, so
/// installing from anywhere that will not last breaks both later, silently.
struct BundleLocationTests {
    private static let home = URL(filePath: "/Users/me", directoryHint: .isDirectory)

    private static func location(_ path: String) -> BundleLocation {
        BundleLocation.check(URL(filePath: path, directoryHint: .isDirectory), home: home)
    }

    @Test("Inside an Applications folder is accepted", arguments: [
        "/Applications/Kalends.app",
        "/Applications/Utilities/Kalends.app",
        "/Users/me/Applications/Kalends.app",
    ])
    func accepted(_ path: String) {
        #expect(Self.location(path) == .installed)
    }

    @Test("Anywhere else is refused", arguments: [
        "/Users/me/Downloads/Kalends.app",
        "/Users/me/Desktop/Kalends.app",
        "/Users/other/Applications/Kalends.app",
        "/Applications Old/Kalends.app",
        "/ApplicationsX/Kalends.app",
        "/Applications/../Users/me/Downloads/Kalends.app",
        "/Volumes/Disk/Applications/Kalends.app",
    ])
    func refused(_ path: String) {
        #expect(Self.location(path) == .elsewhere(path))
    }

    @Test("The Applications folder itself is not an installed app")
    func folderItself() {
        #expect(Self.location("/Applications") != .installed)
        #expect(Self.location("/Users/me/Applications") != .installed)
    }

    // The path observed on 2026-12-12, opening the notarised zip unmoved.
    @Test("A copy macOS translocated is recognised as such")
    func translocated() {
        let path = "/private/var/folders/3l/2hwqsrj907l13_t3lnsw6xd40000gn/T/AppTranslocation/B4CC3CA4-8C5C-4E31-BF04-A7CB2972DE65/d/Kalends.app"
        #expect(Self.location(path) == .translocated)
    }

    @Test("Only an accepted location has no refusal")
    func refusals() {
        #expect(BundleLocation.installed.refusal == nil)
        #expect(BundleLocation.translocated.refusal?.contains("temporary copy") == true)
        #expect(BundleLocation.elsewhere("/tmp/Kalends.app").refusal?.contains("/tmp/Kalends.app") == true)
    }
}
