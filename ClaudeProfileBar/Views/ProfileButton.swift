import SwiftUI

/// A pill-shaped button that switches to a profile. The active one is tinted and ticked.
struct ProfileButton: View {
    /// Order of the pieces, so the two buttons mirror each other across the panel:
    /// Personal reads "[icon] Personal ✓", Work reads "✓ Work [icon]".
    enum Layout {
        case iconFirst
        case iconLast
    }

    let profile: Profile
    let isActive: Bool
    var layout = Layout.iconFirst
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
        .help(isActive ? "\(profile.title) is active" : "Switch to \(profile.title)")
    }

    private var icon: some View {
        Image(systemName: profile.symbol)
            .foregroundStyle(profile.tint)
    }

    private var name: some View {
        Text(profile.title)
            .fontWeight(.semibold)
    }

    @ViewBuilder private var checkmark: some View {
        if isActive {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(profile.tint)
        }
    }
}

#Preview {
    VStack(spacing: 12) {
        HStack {
            ProfileButton(profile: .personal, isActive: true, layout: .iconFirst) {}
            Spacer()
            ProfileButton(profile: .work, isActive: false, layout: .iconLast) {}
        }
        HStack {
            ProfileButton(profile: .personal, isActive: false, layout: .iconFirst) {}
            Spacer()
            ProfileButton(profile: .work, isActive: true, layout: .iconLast) {}
        }
    }
    .padding()
    .frame(width: 300)
}
