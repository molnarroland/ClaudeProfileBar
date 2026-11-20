import SwiftUI

@main
struct ClaudeProfileBarApp: App {
    @StateObject private var store: ProfileStore
    @StateObject private var switcher: ProfileSwitcher
    @StateObject private var monitor: UsageMonitor

    init() {
        let store = ProfileStore()
        _store = StateObject(wrappedValue: store)
        _switcher = StateObject(wrappedValue: ProfileSwitcher(store: store))
        _monitor = StateObject(wrappedValue: UsageMonitor(store: store))
    }

    var body: some Scene {
        MenuBarExtra {
            LivePanel(store: store, switcher: switcher, monitor: monitor)
        } label: {
            MenuBarLabel(
                entries: (store.active.isSplit ? ClaudeApp.allCases : [.desktop]).map { app in
                    let profile = store.activeProfile(app)
                    return .init(symbol: profile.symbol, session: monitor.usage[profile.id]?.report?.fiveHour)
                },
                isSwitching: switcher.isBusy
            )
        }
        .menuBarExtraStyle(.window)   // a panel rather than a menu, so the bars can render
    }
}

/// Connects the live models to the (model-free) PanelView.
private struct LivePanel: View {
    @ObservedObject var store: ProfileStore
    @ObservedObject var switcher: ProfileSwitcher
    @ObservedObject var monitor: UsageMonitor

    var body: some View {
        PanelView(
            profiles: store.profiles,
            active: store.active,
            shown: store.shownByKind,
            scope: store.switchScope,
            isSwitching: switcher.isBusy,
            switchStatus: switcher.status,
            usage: monitor.usage,
            isRefreshing: monitor.isRefreshing,
            lastUpdated: monitor.lastUpdated,
            actions: PanelActions(
                switchTo: { profile in Task { await switcher.switchTo(profile, scope: store.switchScope) } },
                show: { profile in store.show(profile.id) },
                // Deferred: the segmented picker calls this during a view update,
                // and changing a @Published value there is undefined behaviour.
                setScope: { scope in DispatchQueue.main.async { store.switchScope = scope } },
                refresh: { Task { await monitor.refreshAll() } },
                signIn: ClaudeCode.openSignIn,
                openOptions: {
                    AuxiliaryWindow.options.show {
                        LiveOptions(store: store, switcher: switcher, monitor: monitor)
                    }
                },
                quit: { NSApp.terminate(nil) }
            )
        )
    }
}

/// Connects the live models to the (model-free) OptionsView.
private struct LiveOptions: View {
    @ObservedObject var store: ProfileStore
    @ObservedObject var switcher: ProfileSwitcher
    @ObservedObject var monitor: UsageMonitor

    var body: some View {
        OptionsView(
            profiles: store.profiles,
            active: store.active,
            usage: monitor.usage,
            opensAtLogin: $switcher.opensAtLogin,
            actions: OptionsActions(
                add: { name, kind, symbol in
                    try store.add(name: name, kind: kind, symbol: symbol)
                    Task { await monitor.refreshAll() }   // picks up sign-ins left by a removed profile
                },
                update: { id, name, kind, symbol in
                    store.update(id, name: name, kind: kind, symbol: symbol)
                },
                remove: { profile in
                    if Alerts.confirmRemoving(profile) { store.remove(profile.id) }
                }
            )
        )
    }
}

/// A regular window (Options), managed with AppKit.
///
/// A SwiftUI `Window` scene opened from a MenuBarExtra panel doesn't reliably appear in a
/// menu-bar-only (LSUIElement) app, so the window is created here and brought to the front
/// explicitly. It is created once and reused; closing it only hides it.
@MainActor
final class AuxiliaryWindow {
    static let options = AuxiliaryWindow(title: "Options")

    private let title: String
    private var window: NSWindow?
    private var hosting: NSHostingController<AnyView>?

    private init(title: String) { self.title = title }

    /// Shows the window. If it's already open, its content is replaced.
    func show(content: () -> some View) {
        let view = AnyView(content())
        let window: NSWindow
        if let existing = self.window, let hosting {
            hosting.rootView = view
            window = existing
        } else {
            window = makeWindow(content: view)
            self.window = window
        }

        NSApp.activate()
        if !window.isVisible { window.center() }
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()   // in front even if activation is refused
    }

    private func makeWindow(content: AnyView) -> NSWindow {
        let hosting = NSHostingController(rootView: content)
        self.hosting = hosting
        // Only the minimum size: .preferredContentSize makes SwiftUI resize the window
        // during its own layout pass (layout recursion warning) and fights user resizing.
        hosting.sizingOptions = [.minSize]
        let window = NSWindow(contentViewController: hosting)
        window.title = title
        window.styleMask = [.titled, .closable, .resizable]
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.moveToActiveSpace]
        window.setFrameAutosaveName(title)
        return window
    }
}
