import SwiftUI

@main
struct ClaudeProfileBarApp: App {
    @StateObject private var switcher = ProfileSwitcher()
    @StateObject private var monitor = UsageMonitor()

    var body: some Scene {
        MenuBarExtra {
            PanelView(switcher: switcher, monitor: monitor)
        } label: {
            HStack(spacing: 3) {
                Image(systemName: switcher.isBusy ? "arrow.triangle.2.circlepath"
                                                  : switcher.active.symbol)
                if let session = monitor.usage[switcher.active]?.report?.fiveHour {
                    Text("\(Int(session.utilization.rounded()))%").monospacedDigit()
                }
            }
        }
        .menuBarExtraStyle(.window)      // a panel, so the usage bars can render
    }
}

struct PanelView: View {
    @ObservedObject var switcher: ProfileSwitcher
    @ObservedObject var monitor: UsageMonitor

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Profile.allCases) { profile in
                ProfileRow(profile: profile,
                           isActive: switcher.active == profile,
                           usage: monitor.usage[profile]) {
                    Task { await switcher.switchTo(profile) }
                }
                .disabled(switcher.isBusy)
            }

            Divider().padding(.vertical, 2)

            Text(statusLine)
                .font(.caption).foregroundStyle(.secondary)

            HStack {
                Toggle("Open at Login", isOn: $switcher.opensAtLogin)
                    .toggleStyle(.checkbox).font(.caption)
                Spacer()
                Button {
                    Task { await monitor.refreshAll() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(monitor.isRefreshing)
                .help("Refresh usage")
                Button("Quit") { NSApp.terminate(nil) }
            }
            .controlSize(.small)
        }
        .padding(12)
        .frame(width: 290)
    }

    private var statusLine: String {
        guard let date = monitor.usage[switcher.active]?.fetchedAt else { return switcher.status }
        let ago = date.formatted(.relative(presentation: .named))
        return "\(switcher.status) · usage updated \(ago)"
    }
}

struct ProfileRow: View {
    let profile: Profile
    let isActive: Bool
    let usage: ProfileUsage?
    let select: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            rowButton
            // Outside the row button, so clicking it doesn't switch profiles.
            if usage?.needsSignIn == true {
                Button("Sign in \(profile.title)…") { UsageMonitor.openSignIn(for: profile) }
                    .controlSize(.small)
                    .padding(.leading, 10)
            }
        }
    }

    private var rowButton: some View {
        Button(action: select) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: profile.symbol)
                    Text(profile.title).fontWeight(.semibold)
                    Spacer()
                    if isActive { Image(systemName: "checkmark").foregroundStyle(.tint) }
                }
                if let report = usage?.report {
                    LimitBar(label: "Session", window: report.fiveHour)
                    LimitBar(label: "Week", window: report.sevenDay)
                    LimitBar(label: "Week, Opus", window: report.sevenDayOpus)
                }
                if let note = usage?.note {
                    Text(note).font(.caption).foregroundStyle(.secondary)
                } else if usage?.report == nil {
                    Text("Loading usage…").font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .background(isActive ? Color.accentColor.opacity(0.12) : .clear,
                        in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }
}

struct LimitBar: View {
    let label: String
    let window: UsageWindow?

    var body: some View {
        if let window {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(label)
                    Spacer()
                    Text("\(Int(window.utilization.rounded()))%").monospacedDigit()
                }
                .font(.caption)
                ProgressView(value: min(window.utilization, 100), total: 100)
                    .tint(color(for: window.utilization))
                if let reset = window.resetsAt {
                    Text("Resets \(reset.formatted(.relative(presentation: .named)))")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func color(for pct: Double) -> Color {
        pct >= 90 ? .red : pct >= 70 ? .orange : .green
    }
}
