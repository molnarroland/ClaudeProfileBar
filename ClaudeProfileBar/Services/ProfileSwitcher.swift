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

        if isSetUp {
            recoverDesktopFolders()
            try? ClaudeCode.activate(store.activeProfile(.code))
        } else {
            Task { await runFirstTimeSetup() }
        }
    }

    private var isSetUp: Bool { defaults.bool(forKey: DefaultsKey.setupDone) }

    /// Repairs what an interrupted switch left behind, or says what needs doing by hand.
    private func recoverDesktopFolders() {
        do {
            let owner = try ClaudeDesktop.recover(saved: store.activeProfile(.desktop), among: store.profiles)
            if owner.id != store.active.desktop { store.setActive(owner.id, in: [.desktop]) }
        } catch {
            status = error.localizedDescription
        }
    }

    // MARK: Switching

    /// Makes `target` the profile of every app in `scope` that isn't already using it.
    /// Until first-time setup has succeeded, this runs the setup instead.
    func switchTo(_ target: Profile, scope: SwitchScope) async {
        guard !isBusy else { return }
        // Nothing may be moved before the backup exists.
        guard isSetUp else { return await runFirstTimeSetup() }

        let apps = scope.apps.filter { store.active[$0] != target.id }
        guard !apps.isEmpty else { return }
        let switchesDesktop = apps.contains(.desktop)
        if switchesDesktop, ClaudeDesktop.isRunning, !Alerts.confirmClosingDesktop() { return }

        await perform {
            let what = apps.count == 2 ? "" : " \(apps.first!.fullName)"
            let switching = "Switching\(what) to \(target.name)…"
            self.status = switching

            // Desktop goes first: it's the step that can fail, and if it does, Code stays put.
            try await self.reopeningDesktop { quit in
                if switchesDesktop {
                    self.status = "Quitting Claude…"
                    try await quit()
                    self.status = switching

                    let current = try ClaudeDesktop.recover(
                        saved: self.store.activeProfile(.desktop), among: self.store.profiles)
                    if current.id != target.id {
                        try ClaudeDesktop.swapDataFolder(from: current, to: target)
                    }
                    self.store.setActive(target.id, in: [.desktop])
                }
                if apps.contains(.code) {
                    try ClaudeCode.activate(target)
                    self.store.setActive(target.id, in: [.code])
                }
            }
        }
    }

    // MARK: First run

    /// Asks which account is signed in now, backs everything up, and adopts the
    /// current Claude Desktop and Claude Code setup as that profile.
    private func runFirstTimeSetup() async {
        guard !isBusy else { return }
        guard let current = Alerts.askWhichProfileIsSignedIn(among: store.profiles) else {
            NSApp.terminate(nil)
            return
        }

        let succeeded = await perform {
            var backup = URL.homeDirectory
            try await self.reopeningDesktop { quit in
                self.status = "Quitting Claude…"
                try await quit()

                self.status = "Backing up…"
                backup = try await Backup.make()

                try ClaudeCode.seed(current)
                try ClaudeCode.installShellHook()
                try ClaudeCode.activate(current)
                self.store.setActive(current.id, in: Set(ClaudeApp.allCases))
                self.defaults.set(true, forKey: DefaultsKey.setupDone)
            }

            Alerts.show("Setup complete", """
                Backup: \(backup.path(percentEncoded: false))

                Open a new terminal and run claude. If it asks you to sign in, \
                run /login once with your \(current.name) account.
                """)
        }
        if !succeeded {
            // Once setup is recorded, only reopening Claude can have failed.
            Alerts.show(isSetUp ? "Claude didn't reopen" : "Setup failed",
                        isSetUp ? status : status + "\n\nClick a profile in the panel to try again.")
        }
    }

    // MARK: Helpers

    /// Runs `job`, which may call `quit` to close Claude Desktop. If it was running,
    /// it's reopened afterwards, whether the job succeeded or not.
    private func reopeningDesktop(
        _ job: @MainActor (_ quit: @MainActor () async throws -> Void) async throws -> Void
    ) async throws {
        var wasRunning = false
        // Setup may not have completed, in which case Claude keeps its usual environment.
        func reopen() async throws {
            guard wasRunning else { return }
            try await ClaudeDesktop.launch(as: isSetUp ? store.activeProfile(.desktop) : nil)
        }
        do {
            try await job { wasRunning = try await ClaudeDesktop.quit() }
        } catch {
            try? await reopen()   // the job's error is the one to report
            throw error
        }
        try await reopen()
    }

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
