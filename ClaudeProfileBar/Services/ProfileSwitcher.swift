import AppKit
import ServiceManagement

/// Owns which profile is active and performs switches for both Claude Desktop and Claude Code.
@MainActor
final class ProfileSwitcher: ObservableObject {
    @Published private(set) var active: Profile
    @Published private(set) var isBusy = false
    /// Progress or error text for the panel. Empty means there is nothing to report.
    @Published private(set) var status = ""

    private enum DefaultsKey {
        static let activeProfile = "activeProfile"
        static let setupDone = "setupDone"
    }

    private let defaults = UserDefaults.standard

    init() {
        active = defaults.string(forKey: DefaultsKey.activeProfile).flatMap(Profile.init) ?? .personal

        if defaults.bool(forKey: DefaultsKey.setupDone) {
            try? ClaudeCode.activate(active)
        } else {
            Task { await runFirstTimeSetup() }
        }
    }

    // MARK: Switching

    func switchTo(_ target: Profile) async {
        guard target != active, !isBusy else { return }
        if ClaudeDesktop.isRunning, !Alerts.confirmClosingDesktop() { return }

        await perform {
            self.status = "Quitting Claude…"
            let wasRunning = try await ClaudeDesktop.quit()

            self.status = "Switching to \(target.title)…"
            try ClaudeDesktop.swapDataFolder(from: self.active, to: target)
            try ClaudeCode.activate(target)
            self.setActive(target)

            if wasRunning { try await ClaudeDesktop.launch() }
        }
    }

    // MARK: First run

    /// Asks which account is signed in now, backs everything up, and adopts the
    /// current Claude Desktop and Claude Code setup as that profile.
    private func runFirstTimeSetup() async {
        guard let current = Alerts.askWhichProfileIsSignedIn() else {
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
            self.setActive(current)
            self.defaults.set(true, forKey: DefaultsKey.setupDone)

            if wasRunning { try await ClaudeDesktop.launch() }

            Alerts.show("Setup complete", """
                Backup: \(backup.path(percentEncoded: false))

                Open a new terminal and run claude. If it asks you to sign in, \
                run /login once with your \(current.title) account.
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

    private func setActive(_ profile: Profile) {
        active = profile
        defaults.set(profile.rawValue, forKey: DefaultsKey.activeProfile)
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
