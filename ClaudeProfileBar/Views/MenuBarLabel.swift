import SwiftUI

/// The menu bar item: the active profile's icon plus its session usage. When Claude Desktop
/// and Claude Code use different profiles, both appear, Desktop's first.
/// While switching, it becomes a spinning-arrows symbol.
struct MenuBarLabel: View {
    struct Entry {
        let symbol: String
        let session: UsageWindow?
    }

    let entries: [Entry]
    let isSwitching: Bool

    var body: some View {
        HStack(spacing: 3) {
            if isSwitching {
                Image(systemName: "arrow.triangle.2.circlepath")
            } else {
                ForEach(entries.indices, id: \.self) { index in
                    if index > 0 { Text("·") }
                    Image(systemName: entries[index].symbol)
                    if let session = entries[index].session {
                        Text(session.percentText)
                            .monospacedDigit()
                    }
                }
            }
        }
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 10) {
        MenuBarLabel(entries: [.init(symbol: PreviewData.personal.symbol, session: PreviewData.window(42, hours: 2))], isSwitching: false)
        MenuBarLabel(entries: [.init(symbol: PreviewData.work.symbol, session: PreviewData.window(7, hours: 4))], isSwitching: false)
        MenuBarLabel(entries: [.init(symbol: PreviewData.personal.symbol, session: PreviewData.window(42, hours: 2)),
                               .init(symbol: PreviewData.work.symbol, session: PreviewData.window(7, hours: 4))], isSwitching: false)
        MenuBarLabel(entries: [.init(symbol: PreviewData.work.symbol, session: nil)], isSwitching: true)
        MenuBarLabel(entries: [.init(symbol: PreviewData.personal.symbol, session: nil)], isSwitching: false)
    }
    .padding()
}
