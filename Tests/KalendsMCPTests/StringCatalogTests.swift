import Foundation
import Testing

/// SwiftPM compiles the window's string catalog but does not extract keys from
/// the code, and a key missing from it, or missing its French, falls back to
/// English with nothing to say so.
struct StringCatalogTests {
    private static let catalog = PackageResources.root
        .appending(path: "Sources/KalendsApp/Resources/Localizable.xcstrings")
    private static let window = PackageResources.root.appending(path: "Sources/KalendsApp")

    private static func entries() throws -> [String: Any] {
        let data = try Data(contentsOf: catalog)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        return json?["strings"] as? [String: Any] ?? [:]
    }

    /// Every `Text("…", bundle: .module)` literal in the window's sources.
    private static func keysInCode() throws -> Set<String> {
        let literal = /Text\(\s*"((?:[^"\\]|\\.)*)",\s*bundle:\s*\.module/
        var keys: Set<String> = []
        let files = try FileManager.default.contentsOfDirectory(at: window, includingPropertiesForKeys: nil)
        for file in files where file.pathExtension == "swift" {
            let source = try String(contentsOf: file, encoding: .utf8)
            for match in source.matches(of: literal) {
                keys.insert(String(match.1).replacing("\\\"", with: "\""))
            }
        }
        return keys
    }

    @Test("Every string in the catalog has a French translation")
    func french() throws {
        let entries = try Self.entries()
        #expect(!entries.isEmpty)
        for (key, value) in entries {
            let unit = ((value as? [String: Any])?["localizations"] as? [String: Any])?["fr"]
                .flatMap { ($0 as? [String: Any])?["stringUnit"] as? [String: Any] }
            #expect(unit?["state"] as? String == "translated", "\(key)")
            #expect((unit?["value"] as? String)?.isEmpty == false, "\(key)")
        }
    }

    @Test("Every string the window shows is in the catalog")
    func coverage() throws {
        let keys = try Self.keysInCode()
        let catalogued = Set(try Self.entries().keys)
        #expect(keys.count > 20)
        #expect(keys.subtracting(catalogued).isEmpty, "\(keys.subtracting(catalogued).sorted())")
    }
}
