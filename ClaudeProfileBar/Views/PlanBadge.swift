import SwiftUI

/// A small tinted capsule with the account's plan, e.g. "Max".
struct PlanBadge: View {
    let plan: String
    let tint: Color

    var body: some View {
        Text(plan)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(tint.opacity(0.15), in: Capsule())
            .fixedSize()
    }
}

/// Marks an active profile in lists: a filled tick when both apps use it,
/// or the app's icon when only Claude Desktop or only Claude Code does.
struct ActiveTick: View {
    let tint: Color
    var apps: Set<ClaudeApp> = Set(ClaudeApp.allCases)

    var body: some View {
        if !apps.isEmpty {
            Image(systemName: Self.symbol(for: apps))
                .font(.caption)
                .foregroundStyle(tint)
                .help(Self.help(for: apps))
        }
    }

    static func symbol(for apps: Set<ClaudeApp>) -> String {
        apps.count == 1 ? apps.first!.symbol : "checkmark.circle.fill"
    }

    static func help(for apps: Set<ClaudeApp>) -> String {
        apps.count == 1 ? "Active in \(apps.first!.fullName)" : "Active in Claude Desktop and Claude Code"
    }
}

#Preview {
    HStack {
        PlanBadge(plan: "Pro", tint: .blue)
        PlanBadge(plan: "Team", tint: .orange)
        ActiveTick(tint: .blue)
        ActiveTick(tint: .blue, apps: [.desktop])
        ActiveTick(tint: .orange, apps: [.code])
    }
    .padding()
}
