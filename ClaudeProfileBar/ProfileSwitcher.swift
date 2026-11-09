import AppKit
import ServiceManagement

enum SwitchError: LocalizedError {
    case claudeDidNotQuit, claudeNotInstalled
    case slotOccupied(String)

    var errorDescription: String? {
        switch self {
        case .claudeDidNotQuit:   "Claude didn't quit. Close any open dialogs in Claude and try again."
        case .claudeNotInstalled: "Claude Desktop isn't installed in /Applications."
        case .slotOccupied(let n): "\(n) already exists. Rename or remove it, then switch again."
        }
    }
}

@MainActor
final class ProfileSwitcher: ObservableObject {
    @Published private(set) var active: Profile
    @Published private(set) var isBusy = false
    @Published private(set) var status = ""

    // Check yours with:  osascript -e 'id of app "Claude"'
    private let desktopBundleID = "com.anthropic.claudefordesktop"
    private let fm = FileManager.default
    private let home = URL.homeDirectory
    private let support = URL.applicationSupportDirectory
    private var liveFolder: URL { support.appending(path: "Claude") }
    private var pointerFile: URL { home.appending(path: ".config/claude-profile/active") }
    private let setupDoneKey = "setupDone"
    private let hookMarker = "# >>> claude-profile-bar >>>"

    init() {
        let saved = UserDefaults.standard.string(forKey: "activeProfile")
        active = saved.flatMap(Profile.init(rawValue:)) ?? .personal
        status = "Active: \(active.title)"
        if UserDefaults.standard.bool(forKey: setupDoneKey) {
            try? applyCodeProfile(active)
        } else {
            Task { await firstRunSetup() }
        }
    }

    // MARK: First run

    private func firstRunSetup() async {
        NSApp.activate()
        let ask = NSAlert()
        ask.messageText = "Which account is Claude signed in to right now?"
        ask.informativeText = """
            Claude Profile Bar will quit Claude Desktop, back up your Claude data \
            to a Claude-Backup folder in your home folder, and keep your current \
            sign-in as the profile you pick. The other profile starts signed out.
            """
        Profile.allCases.forEach { ask.addButton(withTitle: $0.title) }
        ask.addButton(withTitle: "Quit")
        let pick = ask.runModal().rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
        guard Profile.allCases.indices.contains(pick) else { NSApp.terminate(nil); return }
        let current = Profile.allCases[pick]

        isBusy = true
        defer { isBusy = false }
        do {
            status = "Quitting Claude…"
            let wasRunning = try await quitDesktop()

            status = "Backing up…"
            let backup = try await backUp()

            try seedCodeProfile(current)
            try installShellHook()
            try applyCodeProfile(current)

            active = current
            UserDefaults.standard.set(current.rawValue, forKey: "activeProfile")
            UserDefaults.standard.set(true, forKey: setupDoneKey)

            if wasRunning { try await launchDesktop() }
            status = "Active: \(current.title)"
            showAlert("Setup complete", """
                Backup: \(backup.path(percentEncoded: false))

                Open a new terminal and run claude. If it asks you to sign in, \
                run /login once with your \(current.title) account.
                """)
        } catch {
            status = error.localizedDescription
            showAlert("Setup failed", error.localizedDescription + "\n\nQuit and reopen the app to try again.")
        }
    }

    /// Copies the Claude Desktop folder, ~/.claude and ~/.claude.json to ~/Claude-Backup-<timestamp>.
    private func backUp() async throws -> URL {
        let stamp = Date.now.formatted(.iso8601).replacing(":", with: "-")
        let dest = home.appending(path: "Claude-Backup-\(stamp)")
        let items = [liveFolder, home.appending(path: ".claude"), home.appending(path: ".claude.json")]
        try await Task.detached {
            let fm = FileManager.default
            try fm.createDirectory(at: dest, withIntermediateDirectories: true)
            for item in items where fm.fileExists(atPath: item.path) {
                try fm.copyItem(at: item, to: dest.appending(path: item.lastPathComponent))
            }
        }.value
        return dest
    }

    /// Copies the existing Claude Code config into the picked profile's directory.
    /// With CLAUDE_CONFIG_DIR set, Claude Code keeps .claude.json inside that dir.
    private func seedCodeProfile(_ profile: Profile) throws {
        let dir = profile.codeConfigDir
        let oldDir = home.appending(path: ".claude")
        if !fm.fileExists(atPath: dir.path), fm.fileExists(atPath: oldDir.path) {
            try fm.copyItem(at: oldDir, to: dir)
        }
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let json = home.appending(path: ".claude.json")
        let jsonDest = dir.appending(path: ".claude.json")
        if fm.fileExists(atPath: json.path), !fm.fileExists(atPath: jsonDest.path) {
            try fm.copyItem(at: json, to: jsonDest)
        }
    }

    /// Appends a `claude` function to ~/.zshrc so already-open terminals follow switches.
    /// Appends rather than rewrites, so a symlinked dotfile stays a symlink.
    private func installShellHook() throws {
        let rc = home.appending(path: ".zshrc")
        let existing = (try? String(contentsOf: rc, encoding: .utf8)) ?? ""
        guard !existing.contains(hookMarker) else { return }
        let hook = """

            \(hookMarker)
            # Claude Code follows the profile picked in Claude Profile Bar
            claude() {
              local dir
              dir="$(cat ~/.config/claude-profile/active 2>/dev/null)"
              CLAUDE_CONFIG_DIR="${dir:-$HOME/.claude}" command claude "$@"
            }
            # <<< claude-profile-bar <<<

            """
        if !fm.fileExists(atPath: rc.path) { fm.createFile(atPath: rc.path, contents: nil) }
        let handle = try FileHandle(forWritingTo: rc)
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(hook.utf8))
    }

    private func showAlert(_ title: String, _ text: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        NSApp.activate()
        alert.runModal()
    }

    // MARK: Switching

    func switchTo(_ target: Profile) async {
        guard target != active, !isBusy, confirmQuitIfRunning() else { return }
        isBusy = true
        defer { isBusy = false }

        do {
            status = "Quitting Claude…"
            let wasRunning = try await quitDesktop()

            status = "Switching to \(target.title)…"
            try swapDesktopFolder(from: active, to: target)
            try applyCodeProfile(target)

            active = target
            UserDefaults.standard.set(target.rawValue, forKey: "activeProfile")

            if wasRunning { try await launchDesktop() }
            status = "Active: \(target.title)"
        } catch {
            status = error.localizedDescription
        }
    }

    private var isDesktopRunning: Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: desktopBundleID).isEmpty
    }

    /// Asks before closing Claude Desktop. Returns false if the user cancels.
    private func confirmQuitIfRunning() -> Bool {
        guard isDesktopRunning else { return true }
        let alert = NSAlert()
        alert.messageText = "Claude Desktop is running"
        alert.informativeText = "It will be closed to switch profiles and reopened afterwards. Save anything you're typing in it first."
        alert.addButton(withTitle: "Close Claude and Switch")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate()
        return alert.runModal() == .alertFirstButtonReturn
    }

    /// Politely quits Claude Desktop. Returns true if it was running.
    private func quitDesktop() async throws -> Bool {
        let apps = NSRunningApplication.runningApplications(
            withBundleIdentifier: desktopBundleID)
        guard !apps.isEmpty else { return false }

        apps.forEach { $0.terminate() }
        for _ in 0..<50 {                        // up to 10 seconds
            if apps.allSatisfy(\.isTerminated) { return true }
            try await Task.sleep(for: .milliseconds(200))
        }
        throw SwitchError.claudeDidNotQuit
    }

    /// Claude → Claude-<current>, then Claude-<target> → Claude.
    private func swapDesktopFolder(from current: Profile, to target: Profile) throws {
        let parked   = support.appending(path: current.desktopFolderName)
        let incoming = support.appending(path: target.desktopFolderName)

        if fm.fileExists(atPath: parked.path) {
            throw SwitchError.slotOccupied(parked.lastPathComponent)
        }
        if fm.fileExists(atPath: liveFolder.path) {
            try fm.moveItem(at: liveFolder, to: parked)
        }
        if fm.fileExists(atPath: incoming.path) {
            do {
                try fm.moveItem(at: incoming, to: liveFolder)
            } catch {
                try? fm.moveItem(at: parked, to: liveFolder)   // roll back
                throw error
            }
        }
        // No incoming folder = first use of this profile.
        // Claude creates a fresh one and shows its sign-in screen.
    }

    /// Points Claude Code at the profile: the pointer file (read by the shell hook)
    /// and the launchd environment (for apps opened afterwards, e.g. VS Code, JetBrains).
    private func applyCodeProfile(_ profile: Profile) throws {
        let path = profile.codeConfigPath   // no trailing slash: must match the keychain hash
        try fm.createDirectory(at: profile.codeConfigDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: pointerFile.deletingLastPathComponent(),
                               withIntermediateDirectories: true)
        try path.write(to: pointerFile, atomically: true, encoding: .utf8)

        let launchctl = Process()
        launchctl.executableURL = URL(filePath: "/bin/launchctl")
        launchctl.arguments = ["setenv", "CLAUDE_CONFIG_DIR", path]
        try? launchctl.run()
    }

    private func launchDesktop() async throws {
        guard let url = NSWorkspace.shared.urlForApplication(
            withBundleIdentifier: desktopBundleID) else {
            throw SwitchError.claudeNotInstalled
        }
        try await NSWorkspace.shared.openApplication(
            at: url, configuration: NSWorkspace.OpenConfiguration())
    }

    // MARK: Open at Login

    var opensAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            objectWillChange.send()
            try? newValue ? SMAppService.mainApp.register()
                          : SMAppService.mainApp.unregister()
        }
    }
}
