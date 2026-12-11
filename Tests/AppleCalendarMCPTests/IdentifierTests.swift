import AppleCalendarIPC
import AppleCalendarSetup
import Foundation
import Testing

/// The agent's identity is written in several places that nothing links at
/// compile time. A mismatch builds cleanly and fails only at run time: launchd
/// refuses the job, or the bridge finds no service to connect to.
struct IdentifierTests {
    private static func agentPlist() throws -> [String: Any]? {
        try PackageResources.plist("LaunchAgents/\(ServiceControl.agentPlistName)")
    }

    @Test("The launch agent plist is the file SMAppService is told to register")
    func plistFileExists() throws {
        #expect(try Self.agentPlist() != nil)
    }

    @Test("The launch agent's label is the Mach service the bridge connects to")
    func label() throws {
        #expect(try Self.agentPlist()?["Label"] as? String == machServiceName)
    }

    @Test("The launch agent advertises exactly that Mach service")
    func machServices() throws {
        let services = try Self.agentPlist()?["MachServices"] as? [String: Bool]
        #expect(services == [machServiceName: true])
    }

    @Test("The helper requires the identifier the bridge is signed under")
    func bridgeIdentifier() throws {
        let bridge = try PackageResources.plist("BridgeInfo.plist")
        #expect(bridge?["CFBundleIdentifier"] as? String == bridgeSigningIdentifier)
    }
}
