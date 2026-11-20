import SwiftUI

/// What the Options window's buttons do. Defaults are no-ops so previews need no wiring.
struct OptionsActions {
    var add: (_ name: String, _ kind: ProfileKind, _ symbol: String) throws -> Void = { _, _, _ in }
    var update: (_ id: Profile.ID, _ name: String, _ kind: ProfileKind, _ symbol: String) -> Void = { _, _, _, _ in }
    var remove: (Profile) -> Void = { _ in }
}

/// The Options window: profiles grouped by type, plus Open at Login.
struct OptionsView: View {
    let profiles: [Profile]
    let active: ActiveProfiles
    let usage: [Profile.ID: ProfileUsage]
    @Binding var opensAtLogin: Bool
    var actions = OptionsActions()

    @State private var editing: ProfileEditor.Mode?

    var body: some View {
        Form {
            ForEach(ProfileKind.allCases) { kind in
                Section {
                    ForEach(profiles.filter { $0.kind == kind }) { profile in
                        row(profile)
                    }
                    Button("Add \(kind.title) Profile…") { editing = .add(kind) }
                        .buttonStyle(.link)
                } header: {
                    Label(kind.title, systemImage: kind.groupSymbol)
                        .foregroundStyle(kind.tint)
                }
            }
            Section("General") {
                Toggle("Open at Login", isOn: $opensAtLogin)
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 420, idealWidth: 440, minHeight: 320, idealHeight: 520)
        .sheet(item: $editing) { mode in
            ProfileEditor(mode: mode) { name, kind, symbol in
                switch mode {
                case .add:              try actions.add(name, kind, symbol)
                case .edit(let profile): actions.update(profile.id, name, kind, symbol)
                }
            }
        }
    }

    private func row(_ profile: Profile) -> some View {
        let activeApps = active.apps(using: profile.id)
        let isActive = !activeApps.isEmpty
        return HStack(spacing: 10) {
            Image(systemName: profile.symbol)
                .font(.title3)
                .foregroundStyle(profile.tint)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Text(profile.name)
                        .fontWeight(.medium)
                        .lineLimit(1)
                    if let plan = usage[profile.id]?.plan {
                        PlanBadge(plan: plan, tint: profile.tint)
                    }
                    if isActive {
                        ActiveTick(tint: profile.tint, apps: activeApps)
                    }
                }
                Text(profile.displayCodeConfigPath)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer()
            Button("Edit…") { editing = .edit(profile) }
            Button {
                actions.remove(profile)
            } label: {
                Image(systemName: "trash")
            }
            .disabled(isActive)
            .help(isActive ? "The active profile can't be removed" : "Remove \(profile.name)")
        }
        .controlSize(.small)
    }
}

#Preview {
    @Previewable @State var opensAtLogin = true
    OptionsView(
        profiles: PreviewData.profiles,
        active: ActiveProfiles(desktop: PreviewData.personal.id, code: PreviewData.sideProject.id),
        usage: PreviewData.threeAccounts,
        opensAtLogin: $opensAtLogin
    )
}
