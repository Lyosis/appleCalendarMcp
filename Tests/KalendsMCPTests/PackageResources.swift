import Foundation

/// The package's own files, found from this file rather than from the working
/// directory, so the tests read the files that are actually shipped.
enum PackageResources {
    static let root = URL(filePath: #filePath)
        .deletingLastPathComponent()  // KalendsMCPTests
        .deletingLastPathComponent()  // Tests
        .deletingLastPathComponent()  // the package

    static let url = root.appending(path: "Resources")

    static func plist(_ path: String) throws -> [String: Any]? {
        let data = try Data(contentsOf: url.appending(path: path))
        return try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
    }
}
