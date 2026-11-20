import AppKit
import ServiceManagement

/// Performs switches for both Claude Desktop and Claude Code.
/// Which profile is active is kept in the ProfileStore.
@MainActor
final class ProfileSwitcher: ObservableObject {
    @Published private(set) var isBusy = false
    /// Progress or error text for the panel. Empty means there is nothing to report.
    @Published private(set) var status = ""

    private enum DefaultsKey {
        static let setupDone = "setupDone"
    }

    private let store: ProfileStore
    private let defaults = UserDefaults.standard

    init(store: ProfileStore) {
        self.store = store

        if defaults.bool(forKey: DefaultsKey.setupDone) {
            try? ClaudeCode.activate(store.activeProfile(.code))
        } else {
            Task { await runFirstTimeSetup() }
        }
    }

    // MARK: Switching

    /// Makes `target` the profile of every app in `scope` that isn't already using it.
    func switchTo(_ target: Profile, scope: SwitchScope) async {
        let apps = scope.apps.filter { store.active[$0] != target.id }
        guard !apps.isEmpty, !isBusy else { return }
        let switchesDesktop = apps.contains(.desktop)
        if switchesDesktop, ClaudeDesktop.isRunning, !Alerts.confirmClosingDesktop() { return }

        await perform {
            let what = apps.count == 2 ? "" : " \(apps.first!.fullName)"
            self.status = "Switching\(what) to \(target.name)…"

            if apps.contains(.code) {
                try ClaudeCode.activate(target)
                self.store.setActive(target.id, in: [.code])
            }
            if switchesDesktop {
                self.status = "Quitting Claude…"
                let wasRunning = try await ClaudeDesktop.quit()

                self.status = "Switching\(what) to \(target.name)…"
                try ClaudeDesktop.swapDataFolder(from: self.store.activeProfile(.desktop), to: target)
                self.store.setActive(target.id, in: [.desktop])

                if wasRunning { try await ClaudeDesktop.launch() }
            }
        }
    }

    // MARK: First run

    /// Asks which account is signed in now, backs everything up, and adopts the
    /// current Claude Desktop and Claude Code setup as that profile.
    private func runFirstTimeSetup() async {
        guard let current = Alerts.askWhichProfileIsSignedIn(among: store.profiles) else {
            NSApp.terminate(nil)
            return
        }

        let succeeded = await perform {
            self.status = "Quitting Claude…"
            let wasRunning = try await ClaudeDesktop.quit()

            self.status = "Backing up…"
            let backup = try await Backup.make()

            try ClaudeCode.seed(current)
            try ClaudeCode.installShellHook()
            try ClaudeCode.activate(current)
            self.store.setActive(current.id, in: Set(ClaudeApp.allCases))
            self.defaults.set(true, forKey: DefaultsKey.setupDone)

            if wasRunning { try await ClaudeDesktop.launch() }

            Alerts.show("Setup complete", """
                Backup: \(backup.path(percentEncoded: false))

                Open a new terminal and run claude. If it asks you to sign in, \
                run /login once with your \(current.name) account.
                """)
        }
        if !succeeded {
            Alerts.show("Setup failed", status + "\n\nQuit and reopen the app to try again.")
        }
    }

    // MARK: Helpers

    /// Runs a multi-step job with the busy flag set. On failure, shows the error as status.
    @discardableResult
    private func perform(_ job: () async throws -> Void) async -> Bool {
        isBusy = true
        defer { isBusy = false }
        do {
            try await job()
            status = ""
            return true
        } catch {
            status = error.localizedDescription
            return false
        }
    }

    // MARK: Open at Login

    var opensAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            objectWillChange.send()
            if newValue {
                try? SMAppService.mainApp.register()
            } else {
                try? SMAppService.mainApp.unregister()
            }
        }
    }
}

/// One-time safety copy of everything the app is about to move or modify.
@MainActor
enum Backup {
    /// Copies the Claude Desktop folder, ~/.claude and ~/.claude.json to ~/Claude-Backup-<timestamp>.
    static func make() async throws -> URL {
        let stamp = Date.now.formatted(.iso8601).replacing(":", with: "-")
        let destination = URL.homeDirectory.appending(path: "Claude-Backup-\(stamp)")
        let items = [
            ClaudeDesktop.liveDataFolder,
            ClaudeCode.defaultConfigDirectory,
            ClaudeCode.defaultConfigFile,
        ]

        try await Task.detached {
            let fileManager = FileManager.default
            try fileManager.createDirectory(at: destination, withIntermediateDirectories: true)
            for item in items where fileManager.fileExists(atPath: item.path) {
                try fileManager.copyItem(at: item, to: destination.appending(path: item.lastPathComponent))
            }
        }.value
        return destination
    }
}
