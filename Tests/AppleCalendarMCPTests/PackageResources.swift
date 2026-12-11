import Foundation

/// The package's `Resources` folder, found from this file rather than from the
/// working directory, so the tests read the files that are actually shipped.
enum PackageResources {
    static let url = URL(filePath: #filePath)
        .deletingLastPathComponent()  // AppleCalendarMCPTests
        .deletingLastPathComponent()  // Tests
        .deletingLastPathComponent()  // the package
        .appending(path: "Resources")

    static func plist(_ path: String) throws -> [String: Any]? {
        let data = try Data(contentsOf: url.appending(path: path))
        return try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
    }
}
