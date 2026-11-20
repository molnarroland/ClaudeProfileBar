import SwiftUI

/// Popover listing every account of one side, opened from the arrows next to its name.
/// Picking a row changes which account that side of the bars shows; it doesn't switch.
struct AccountChooser: View {
    let kind: ProfileKind
    let profiles: [Profile]
    let shownID: Profile.ID?
    let active: ActiveProfiles
    let usage: [Profile.ID: ProfileUsage]
    let show: (Profile) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(kind.title) account to show")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .padding(.bottom, 2)
            ForEach(profiles) { profile in
                row(profile)
            }
        }
        .padding(6)
        .frame(width: 270)
    }

    private func row(_ profile: Profile) -> some View {
        let isShown = profile.id == shownID
        return Button { show(profile) } label: {
            HStack(spacing: 9) {
                Image(systemName: isShown ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(isShown ? profile.tint : .secondary)
                    .font(.caption)
                Image(systemName: profile.symbol)
                    .foregroundStyle(profile.tint)
                    .frame(width: 18)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        Text(profile.name)
                            .fontWeight(.medium)
                            .lineLimit(1)
                        if let plan = usage[profile.id]?.plan {
                            PlanBadge(plan: plan, tint: profile.tint)
                        }
                        ActiveTick(tint: profile.tint, apps: active.apps(using: profile.id))
                    }
                    Text(summary(for: profile))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(isShown ? profile.tint.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }

    private func summary(for profile: Profile) -> String {
        guard let entry = usage[profile.id] else { return "Loading…" }
        guard let report = entry.report else { return entry.note ?? "No usage yet" }
        let session = report.fiveHour?.percentText ?? "–"
        let week = report.sevenDay?.percentText ?? "–"
        return "Session \(session) · Week \(week)"
    }
}

#Preview {
    AccountChooser(
        kind: .personal,
        profiles: [PreviewData.personal, PreviewData.sideProject],
        shownID: PreviewData.personal.id,
        active: ActiveProfiles(PreviewData.personal.id),
        usage: PreviewData.threeAccounts,
        show: { _ in }
    )
}
