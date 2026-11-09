import SwiftUI

/// The menu bar item: the active profile's icon plus its session usage.
/// While switching, the icon becomes a spinning-arrows symbol.
struct MenuBarLabel: View {
    let active: Profile
    let isSwitching: Bool
    let session: UsageWindow?

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: isSwitching ? "arrow.triangle.2.circlepath" : active.symbol)
            if let session {
                Text(session.percentText)
                    .monospacedDigit()
            }
        }
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 10) {
        MenuBarLabel(active: .personal, isSwitching: false, session: PreviewData.window(42, hours: 2))
        MenuBarLabel(active: .work, isSwitching: false, session: PreviewData.window(7, hours: 4))
        MenuBarLabel(active: .work, isSwitching: true, session: nil)
        MenuBarLabel(active: .personal, isSwitching: false, session: nil)
    }
    .padding()
}
