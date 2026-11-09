import SwiftUI

@main
struct ClaudeProfileBarApp: App {
    @StateObject private var switcher = ProfileSwitcher()
    @StateObject private var monitor = UsageMonitor()

    var body: some Scene {
        MenuBarExtra {
            LivePanel(switcher: switcher, monitor: monitor)
        } label: {
            MenuBarLabel(
                active: switcher.active,
                isSwitching: switcher.isBusy,
                session: monitor.usage[switcher.active]?.report?.fiveHour
            )
        }
        .menuBarExtraStyle(.window)   // a panel rather than a menu, so the bars can render
    }
}

/// Connects the live models to the (model-free) PanelView.
private struct LivePanel: View {
    @ObservedObject var switcher: ProfileSwitcher
    @ObservedObject var monitor: UsageMonitor

    var body: some View {
        PanelView(
            active: switcher.active,
            isSwitching: switcher.isBusy,
            switchStatus: switcher.status,
            usage: monitor.usage,
            isRefreshing: monitor.isRefreshing,
            lastUpdated: monitor.lastUpdated,
            opensAtLogin: $switcher.opensAtLogin,
            actions: PanelActions(
                switchTo: { profile in Task { await switcher.switchTo(profile) } },
                refresh: { Task { await monitor.refreshAll() } },
                signIn: ClaudeCode.openSignIn,
                quit: { NSApp.terminate(nil) }
            )
        )
    }
}
