import SwiftUI

/// What the panel's buttons do. Defaults are no-ops so previews need no wiring.
struct PanelActions {
    var switchTo: (Profile) -> Void = { _ in }
    var refresh: () -> Void = {}
    var signIn: (Profile) -> Void = { _ in }
    var quit: () -> Void = {}
}

/// The panel that drops down from the menu bar icon.
///
/// Layout, top to bottom:
///   [icon Personal ✓]            [✓ Work icon]
///   one bar per limit: Personal fills left from the centre, Work fills right
///   notes / sign-in buttons under each side
///   switch status (only while switching or after an error)
///   Open at Login · ↻ · Quit
///
/// Takes plain values rather than the live models, so it can be previewed
/// without touching the keychain, the network, or Claude Desktop.
struct PanelView: View {
    let active: Profile
    let isSwitching: Bool
    let switchStatus: String
    let usage: [Profile: ProfileUsage]
    let isRefreshing: Bool
    let lastUpdated: Date?
    @Binding var opensAtLogin: Bool
    var actions = PanelActions()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            profilePicker
            usageBars
            ProfileNotesRow(
                personal: usage[.personal],
                work: usage[.work],
                signIn: actions.signIn
            )
            if !switchStatus.isEmpty {
                Text(switchStatus)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Divider()
            footer
        }
        .padding(12)
        .frame(width: 300)
    }

    // MARK: Sections

    private var profilePicker: some View {
        HStack {
            ProfileButton(profile: .personal, isActive: active == .personal, layout: .iconFirst) {
                actions.switchTo(.personal)
            }
            Spacer()
            ProfileButton(profile: .work, isActive: active == .work, layout: .iconLast) {
                actions.switchTo(.work)
            }
        }
        .disabled(isSwitching)
    }

    @ViewBuilder private var usageBars: some View {
        let personal = usage[.personal]?.report
        let work = usage[.work]?.report

        DivergingUsageBar(label: "Session", personal: personal?.fiveHour, work: work?.fiveHour)
        DivergingUsageBar(label: "Week", personal: personal?.sevenDay, work: work?.sevenDay)
        if personal?.sevenDayOpus != nil || work?.sevenDayOpus != nil {
            DivergingUsageBar(label: "Week, Opus", personal: personal?.sevenDayOpus, work: work?.sevenDayOpus)
        }
    }

    private var footer: some View {
        HStack {
            Toggle("Open at Login", isOn: $opensAtLogin)
                .toggleStyle(.checkbox)
            Spacer()
            Button(action: actions.refresh) {
                Image(systemName: "arrow.clockwise")
            }
            .disabled(isRefreshing)
            .help(refreshHelp)
            Button("Quit", action: actions.quit)
        }
        .controlSize(.small)
        .font(.caption)
    }

    private var refreshHelp: String {
        guard let lastUpdated else { return "Refresh usage" }
        return "Refresh usage (updated \(lastUpdated.formatted(.relative(presentation: .named))))"
    }
}

// MARK: - Previews

#Preview("Both signed in") {
    @Previewable @State var opensAtLogin = true
    PanelView(
        active: .personal,
        isSwitching: false,
        switchStatus: "",
        usage: PreviewData.bothSignedIn,
        isRefreshing: false,
        lastUpdated: .now.addingTimeInterval(-120),
        opensAtLogin: $opensAtLogin
    )
}

#Preview("Work active, Opus limit") {
    @Previewable @State var opensAtLogin = false
    PanelView(
        active: .work,
        isSwitching: false,
        switchStatus: "",
        usage: PreviewData.withOpusLimit,
        isRefreshing: false,
        lastUpdated: .now,
        opensAtLogin: $opensAtLogin
    )
}

#Preview("Switching") {
    @Previewable @State var opensAtLogin = true
    PanelView(
        active: .personal,
        isSwitching: true,
        switchStatus: "Switching to Work…",
        usage: PreviewData.bothSignedIn,
        isRefreshing: false,
        lastUpdated: .now,
        opensAtLogin: $opensAtLogin
    )
}

#Preview("Work needs sign-in") {
    @Previewable @State var opensAtLogin = true
    PanelView(
        active: .personal,
        isSwitching: false,
        switchStatus: "",
        usage: PreviewData.workSignedOut,
        isRefreshing: false,
        lastUpdated: .now,
        opensAtLogin: $opensAtLogin
    )
}

#Preview("Loading") {
    @Previewable @State var opensAtLogin = true
    PanelView(
        active: .personal,
        isSwitching: false,
        switchStatus: "",
        usage: [:],
        isRefreshing: true,
        lastUpdated: nil,
        opensAtLogin: $opensAtLogin
    )
}

#Preview("Switch failed") {
    @Previewable @State var opensAtLogin = true
    PanelView(
        active: .personal,
        isSwitching: false,
        switchStatus: SwitchError.slotOccupied("Claude-Personal").localizedDescription,
        usage: PreviewData.bothSignedIn,
        isRefreshing: false,
        lastUpdated: .now,
        opensAtLogin: $opensAtLogin
    )
}
