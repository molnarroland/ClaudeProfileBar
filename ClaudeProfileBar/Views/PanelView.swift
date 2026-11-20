import SwiftUI

/// What the panel's buttons do. Defaults are no-ops so previews need no wiring.
struct PanelActions {
    var switchTo: (Profile) -> Void = { _ in }
    /// Changes which account a side of the bars shows, without switching.
    var show: (Profile) -> Void = { _ in }
    /// Changes which apps clicking a profile switches.
    var setScope: (SwitchScope) -> Void = { _ in }
    var refresh: () -> Void = {}
    var signIn: (Profile) -> Void = { _ in }
    var openOptions: () -> Void = {}
    var quit: () -> Void = {}
}

/// The panel that drops down from the menu bar icon.
///
/// Layout, top to bottom:
///   [icon Personal ✓] ⌃⌄                 ⌃⌄ [✓ Work icon]
///   one bar per limit: the shown Personal account fills left from the centre, Work fills right
///   notes / sign-in buttons under each side
///   switch status (only while switching or after an error)
///   ⚙︎   [Both | 🗔 | >_]   ↻ Quit
///
/// The picker at the bottom sets which apps clicking a profile switches. When Desktop and Code
/// end up on different profiles, each profile's tick becomes the icon of the app using it.
///
/// The arrows appear only on a side with two or more accounts and open the account chooser.
/// Takes plain values rather than the live models, so it can be previewed
/// without touching the keychain, the network, or Claude Desktop.
struct PanelView: View {
    let profiles: [Profile]
    let active: ActiveProfiles
    /// The account each side shows; missing when that side has no profiles.
    let shown: [ProfileKind: Profile]
    /// Which apps clicking a profile switches.
    var scope = SwitchScope.both
    let isSwitching: Bool
    let switchStatus: String
    let usage: [Profile.ID: ProfileUsage]
    let isRefreshing: Bool
    let lastUpdated: Date?
    var actions = PanelActions()

    @State private var chooserKind: ProfileKind?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            usageBars
            ProfileNotesRow(
                personal: shown[.personal].map { ($0, usage[$0.id]) },
                work: shown[.work].map { ($0, usage[$0.id]) },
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
        .frame(width: 320)
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 6) {
            side(.personal)
            Spacer(minLength: 0)
            side(.work)
        }
        .disabled(isSwitching)
    }

    @ViewBuilder
    private func side(_ kind: ProfileKind) -> some View {
        let group = profiles.filter { $0.kind == kind }
        if let profile = shown[kind] {
            HStack(spacing: 1) {
                if kind == .work { chooserButton(kind, count: group.count) }
                ProfileButton(
                    profile: profile,
                    activeApps: active.apps(using: profile.id),
                    layout: kind == .personal ? .iconFirst : .iconLast,
                    scope: scope
                ) {
                    actions.switchTo(profile)
                }
                if kind == .personal { chooserButton(kind, count: group.count) }
            }
        } else {
            Button("Add \(kind.title)…", action: actions.openOptions)
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 9)
        }
    }

    @ViewBuilder
    private func chooserButton(_ kind: ProfileKind, count: Int) -> some View {
        if count >= 2 {
            Button {
                chooserKind = chooserKind == kind ? nil : kind
            } label: {
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 4)
                    .background(chooserKind == kind ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear),
                                in: RoundedRectangle(cornerRadius: 6))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(chooserKind == kind ? .primary : .secondary)
            .help("Choose which \(kind.title.lowercased()) account to show")
            .popover(isPresented: chooserBinding(kind), arrowEdge: .bottom) {
                AccountChooser(
                    kind: kind,
                    profiles: profiles.filter { $0.kind == kind },
                    shownID: shown[kind]?.id,
                    active: active,
                    usage: usage
                ) { profile in
                    actions.show(profile)
                    chooserKind = nil
                }
            }
        }
    }

    private func chooserBinding(_ kind: ProfileKind) -> Binding<Bool> {
        Binding(
            get: { chooserKind == kind },
            set: { if !$0, chooserKind == kind { chooserKind = nil } }
        )
    }

    // MARK: Bars

    @ViewBuilder private var usageBars: some View {
        let personal = shown[.personal].flatMap { usage[$0.id]?.report }
        let work = shown[.work].flatMap { usage[$0.id]?.report }

        DivergingUsageBar(label: "Session", personal: personal?.fiveHour, work: work?.fiveHour)
        DivergingUsageBar(label: "Week", personal: personal?.sevenDay, work: work?.sevenDay)
        if personal?.sevenDayOpus != nil || work?.sevenDayOpus != nil {
            DivergingUsageBar(label: "Week, Opus", personal: personal?.sevenDayOpus, work: work?.sevenDayOpus)
        }
    }

    // MARK: Footer

    /// Options on the left, the switch scope in the middle, refresh and Quit on the right.
    private var footer: some View {
        HStack {
            Button(action: actions.openOptions) {
                Image(systemName: "gearshape")
            }
            .help("Options…")
            Spacer()
            scopePicker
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

    private var scopePicker: some View {
        Picker("Switch", selection: Binding(get: { scope }, set: { actions.setScope($0) })) {
            ForEach(SwitchScope.allCases) { scope in
                Group {
                    if let symbol = scope.symbol {
                        Image(systemName: symbol)
                    } else {
                        Text(scope.title)
                    }
                }
                .accessibilityLabel(scope.fullName)
                .tag(scope)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
        .disabled(isSwitching)
        .help("Clicking a profile switches \(scope.fullName)")
    }

    private var refreshHelp: String {
        guard let lastUpdated else { return "Refresh usage" }
        return "Refresh usage (updated \(lastUpdated.formatted(.relative(presentation: .named))))"
    }
}

// MARK: - Previews

private extension PanelView {
    /// Preview helper: shows the active account on its side and the first account on the other.
    init(profiles: [Profile], activeID: Profile.ID, codeID: Profile.ID? = nil, scope: SwitchScope = .both,
         usage: [Profile.ID: ProfileUsage],
         isSwitching: Bool = false, switchStatus: String = "", isRefreshing: Bool = false, lastUpdated: Date? = .now) {
        let active = ActiveProfiles(desktop: activeID, code: codeID ?? activeID)
        var shown: [ProfileKind: Profile] = [:]
        for kind in ProfileKind.allCases {
            let group = profiles.filter { $0.kind == kind }
            shown[kind] = group.first { active.contains($0.id) } ?? group.first
        }
        self.init(profiles: profiles, active: active, shown: shown, scope: scope, isSwitching: isSwitching,
                  switchStatus: switchStatus, usage: usage, isRefreshing: isRefreshing, lastUpdated: lastUpdated)
    }
}

#Preview("Three accounts") {
    PanelView(profiles: PreviewData.profiles, activeID: PreviewData.personal.id,
              usage: PreviewData.threeAccounts, lastUpdated: .now.addingTimeInterval(-120))
}

#Preview("Two accounts, Opus limit") {
    PanelView(profiles: [PreviewData.personal, PreviewData.work], activeID: PreviewData.work.id,
              usage: PreviewData.withOpusLimit)
}

#Preview("Desktop and Code split") {
    PanelView(profiles: PreviewData.profiles, activeID: PreviewData.personal.id, codeID: PreviewData.work.id,
              scope: .code, usage: PreviewData.threeAccounts)
}

#Preview("Switching") {
    PanelView(profiles: PreviewData.profiles, activeID: PreviewData.personal.id,
              usage: PreviewData.threeAccounts, isSwitching: true, switchStatus: "Switching to Work…")
}

#Preview("Work needs sign-in") {
    PanelView(profiles: PreviewData.profiles, activeID: PreviewData.personal.id,
              usage: PreviewData.workSignedOut)
}

#Preview("No work profile") {
    PanelView(profiles: [PreviewData.personal, PreviewData.sideProject], activeID: PreviewData.personal.id,
              usage: PreviewData.threeAccounts)
}

#Preview("Loading") {
    PanelView(profiles: PreviewData.profiles, activeID: PreviewData.personal.id,
              usage: [:], isRefreshing: true, lastUpdated: nil)
}

#Preview("Switch failed") {
    PanelView(profiles: PreviewData.profiles, activeID: PreviewData.personal.id,
              usage: PreviewData.threeAccounts,
              switchStatus: SwitchError.slotOccupied("Claude-Personal").localizedDescription)
}
