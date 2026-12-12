import KalendsSetup
import SwiftUI

/// Shown instead of the installation steps when the app is not somewhere it
/// can be installed from. See `BundleLocation` for why those steps would break.
struct LocationWarning: View {
    let location: BundleLocation

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 4) {
                Text("Move Kalends to the Applications folder", bundle: .module)
                    .font(.headline)
                detail
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .font(.title3)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.orange.opacity(0.12), in: .rect(cornerRadius: 10))
        .accessibilityElement(children: .combine)
    }

    private var detail: Text {
        switch location {
        case .translocated:
            Text(
                "macOS is running a temporary copy of Kalends because it was opened where it was downloaded. Move it to the Applications folder, then open it again.",
                bundle: .module
            )
        case .elsewhere, .installed:
            Text(
                "The background service and your client's configuration point to where Kalends is, so it has to stay in an Applications folder. Move it there, then open it again.",
                bundle: .module
            )
        }
    }
}
