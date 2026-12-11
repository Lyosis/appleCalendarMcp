import Foundation
import Testing
@testable import AppleCalendarMCP

/// The version lives in three files. A comment claimed the selftest kept the
/// bridge's in step; nothing did, until this.
struct VersionTests {
    @Test("Every embedded plist carries serverVersion", arguments: ["Info.plist", "BridgeInfo.plist"])
    func plist(_ name: String) throws {
        let plist = try PackageResources.plist(name)
        #expect(plist?["CFBundleShortVersionString"] as? String == serverVersion)
    }
}
