import Foundation

/// Whether the app is running from somewhere it can be installed from.
///
/// Two things are tied to the bundle's path at the moment they are made: the
/// launch agent, which launchd binds to the bundle present at registration and
/// silently refuses once that path is gone, and the bridge path the window
/// offers for the client's configuration. Both break if the app is not where it
/// will stay.
///
/// The usual way to get this wrong is to open the app where it was downloaded.
/// macOS then runs a read-only copy under `…/AppTranslocation/…` — measured on
/// 2026-12-12 with the notarised 0.1.0 — and the window offered that temporary
/// path as the command to configure, which stops existing at the latest on the
/// next restart.
public enum BundleLocation: Equatable, Sendable {
    /// Inside /Applications or the current user's ~/Applications.
    case installed
    /// A temporary copy macOS made because the app was opened where it was
    /// downloaded.
    case translocated
    /// Anywhere else; the path, as found.
    case elsewhere(String)

    /// Where this process's bundle is.
    public static var current: BundleLocation {
        check(Bundle.main.bundleURL)
    }

    /// Compares whole path components, not text: `/Applications Old/` is not
    /// inside `/Applications`, and `/Applications/../Users/` is not either.
    public static func check(_ bundleURL: URL, home: URL = .homeDirectory) -> BundleLocation {
        let bundle = normalised(bundleURL).pathComponents

        // Tells the two refusals apart for the wording only. The test that
        // matters is the one below, which this path fails anyway, so a change
        // in how macOS names these copies would cost a less precise message,
        // not a wrong installation. (The API that answers this directly,
        // SecTranslocateIsTranslocatedURL, is not public.)
        if bundle.contains("AppTranslocation") {
            return .translocated
        }

        let roots = [
            URL(filePath: "/Applications", directoryHint: .isDirectory),
            home.appending(path: "Applications", directoryHint: .isDirectory),
        ]
        for root in roots {
            let prefix = normalised(root).pathComponents
            if bundle.count > prefix.count, Array(bundle.prefix(prefix.count)) == prefix {
                return .installed
            }
        }
        // As found, for the message; a directory URL ends in "/", which reads
        // as a folder named "Kalends.app/".
        var path = bundleURL.path(percentEncoded: false)
        if path.count > 1, path.hasSuffix("/") { path.removeLast() }
        return .elsewhere(path)
    }

    /// Why this location is refused, in English for the command line and the
    /// selftest; nil when it is fine. The window has its own, localised wording.
    public var refusal: String? {
        switch self {
        case .installed:
            nil
        case .translocated:
            """
            macOS is running a temporary copy of Kalends, because it was opened \
            where it was downloaded. Move Kalends.app to the Applications folder, \
            then open it again.
            """
        case .elsewhere(let path):
            """
            Kalends.app is at \(path). It has to be in /Applications or \
            ~/Applications: the background service and the client configuration \
            both point to where it is, and break if it moves. Move it there, \
            then try again.
            """
        }
    }

    private static func normalised(_ url: URL) -> URL {
        url.standardizedFileURL.resolvingSymlinksInPath()
    }
}
