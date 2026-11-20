import SwiftUI

/// A pill-shaped button that makes a profile active. An active one is tinted and ticked;
/// when it's active in only one app, that app's icon replaces the tick.
struct ProfileButton: View {
    /// Order of the pieces, so the two sides mirror each other across the panel:
    /// Personal reads "[icon] Personal ✓", Work reads "✓ Work [icon]".
    enum Layout {
        case iconFirst
        case iconLast
    }

    let profile: Profile
    /// The apps using this profile; empty when it isn't active.
    let activeApps: Set<ClaudeApp>
    var layout = Layout.iconFirst
    /// What a click switches.
    var scope = SwitchScope.both
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                switch layout {
                case .iconFirst:
                    icon
                    name
                    checkmark
                case .iconLast:
                    checkmark
                    name
                    icon
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(isActive ? profile.tint.opacity(0.16) : .clear, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(help)
    }

    private var isActive: Bool { !activeApps.isEmpty }

    private var help: String {
        if scope.apps.isSubset(of: activeApps) {
            return "\(profile.name) is active in \(scope.fullName)"
        }
        return "Switch \(scope.fullName) to \(profile.name)"
    }

    private var icon: some View {
        Image(systemName: profile.symbol)
            .foregroundStyle(profile.tint)
    }

    private var name: some View {
        Text(profile.name)
            .fontWeight(.semibold)
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(maxWidth: 96, alignment: layout == .iconFirst ? .leading : .trailing)
            .fixedSize(horizontal: true, vertical: false)
    }

    @ViewBuilder private var checkmark: some View {
        if isActive {
            Image(systemName: ActiveTick.symbol(for: activeApps))
                .foregroundStyle(profile.tint)
                .help(ActiveTick.help(for: activeApps))
        }
    }
}

#Preview {
    VStack(spacing: 12) {
        HStack {
            ProfileButton(profile: PreviewData.personal, activeApps: [.desktop, .code], layout: .iconFirst) {}
            Spacer()
            ProfileButton(profile: PreviewData.work, activeApps: [], layout: .iconLast) {}
        }
        HStack {
            ProfileButton(profile: PreviewData.sideProject, activeApps: [.desktop], layout: .iconFirst) {}
            Spacer()
            ProfileButton(profile: PreviewData.work, activeApps: [.code], layout: .iconLast) {}
        }
    }
    .padding()
    .frame(width: 300)
}
