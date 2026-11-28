import AppKit

/// Controls Claude Desktop: quitting, relaunching, and swapping its data folder.
///
/// Claude Desktop has no profile picker, so a profile *is* a data folder.
/// The active profile's folder lives at ~/Library/Application Support/Claude;
/// the others are parked next to it under their own folder names, e.g. Claude-Work.
/// A small marker file in each folder records which profile it belongs to, so the app
/// can tell whose data is where even if a swap was interrupted.
@MainActor
enum ClaudeDesktop {
    /// Check yours with:  osascript -e 'id of app "Claude"'
    static let bundleID = "com.anthropic.claudefordesktop"

    static let applicationSupport = URL.applicationSupportDirectory
    static let liveDataFolder = applicationSupport.appending(path: liveFolderName)
    private static let liveFolderName = "Claude"
    private static let markerName = ".claude-profile-bar-id"

    /// Folders Claude Desktop uses itself, lowercased. No profile may take these names.
    static let reservedFolderNames: Set<String> = ["claude", "claude-3p"]

    static var isRunning: Bool { !runningInstances.isEmpty }

    /// Politely asks Claude Desktop to quit and waits up to 10 seconds.
    /// Never force-kills, so nothing is left half-written.
    /// - Returns: true if it was running.
    static func quit() async throws -> Bool {
        let apps = runningInstances
        guard !apps.isEmpty else { return false }

        apps.forEach { $0.terminate() }
        for _ in 0..<50 {
            if apps.allSatisfy(\.isTerminated) { return true }
            try await Task.sleep(for: .milliseconds(200))
        }
        throw SwitchError.claudeDidNotQuit
    }

    /// - Parameter profile: the profile whose Claude Code folder Desktop should use, so its
    ///   Code tab matches its account. Without it, Desktop inherits the launchd environment,
    ///   which follows the profile Claude Code (the CLI) is using.
    static func launch(as profile: Profile? = nil) async throws {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            throw SwitchError.claudeNotInstalled
        }
        let configuration = NSWorkspace.OpenConfiguration()
        if let profile {
            try FileManager.default.createDirectory(at: profile.codeConfigDirectory, withIntermediateDirectories: true)
            configuration.environment = ["CLAUDE_CONFIG_DIR": profile.codeConfigPath]
        }
        try await NSWorkspace.shared.openApplication(at: url, configuration: configuration)
    }

    /// Parks the live folder under the current profile's name, then moves the target's folder into its place.
    /// If the target was never used there is nothing to move, and Claude starts at its sign-in screen.
    static func swapDataFolder(from current: Profile, to target: Profile,
                               in root: URL = applicationSupport) throws {
        let fileManager = FileManager.default
        let live = root.appending(path: liveFolderName)
        let parked = root.appending(path: current.desktopFolderName)
        let incoming = root.appending(path: target.desktopFolderName)

        // Never overwrite a parked profile.
        if fileManager.fileExists(atPath: parked.path) {
            throw SwitchError.slotOccupied(parked.lastPathComponent)
        }
        if fileManager.fileExists(atPath: live.path) {
            try mark(live, as: current)
            try fileManager.moveItem(at: live, to: parked)
        }
        guard fileManager.fileExists(atPath: incoming.path) else { return }

        do {
            try mark(incoming, as: target)
            try fileManager.moveItem(at: incoming, to: live)
        } catch {
            rollBack(parked, to: live)
            throw error
        }
    }

    /// Brings the folders and the saved active profile back in step, for example after
    /// the app stopped halfway through a swap. Never overwrites or deletes a folder.
    /// Call it only while Claude Desktop isn't being switched.
    /// - Parameter saved: the profile the app believes is in the live folder.
    /// - Returns: the profile that really is.
    static func recover(saved: Profile, among profiles: [Profile],
                        in root: URL = applicationSupport) throws -> Profile {
        let fileManager = FileManager.default
        let live = root.appending(path: liveFolderName)
        let parked = root.appending(path: saved.desktopFolderName)
        let isParked = fileManager.fileExists(atPath: parked.path)

        guard fileManager.fileExists(atPath: live.path) else {
            // Parked, but nothing took its place: put it back.
            if isParked { try fileManager.moveItem(at: parked, to: live) }
            return saved
        }
        // The marker travels with the data, so it wins over the saved setting.
        if let id = markedProfileID(of: live), let owner = profiles.first(where: { $0.id == id }) {
            return owner
        }
        // An unmarked live folder next to the saved profile's parked one: one of the two
        // is probably a fresh folder Claude made mid-swap. Don't guess which to keep.
        if isParked { throw SwitchError.strayDataFolder(saved.desktopFolderName) }
        try mark(live, as: saved)
        return saved
    }

    /// True when the folder was parked or used by this app.
    static func isMarked(_ folder: URL) -> Bool { markedProfileID(of: folder) != nil }

    /// Puts the parked folder back. If something (Claude, reopened mid-swap) has created
    /// a new live folder meanwhile, that one is set aside, not deleted.
    private static func rollBack(_ parked: URL, to live: URL) {
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: parked.path) else { return }
        if fileManager.fileExists(atPath: live.path) {
            let stamp = Date.now.formatted(.iso8601).replacing(":", with: "-")
            let aside = live.deletingLastPathComponent().appending(path: "Claude-Stray-\(stamp)")
            try? fileManager.moveItem(at: live, to: aside)
        }
        try? fileManager.moveItem(at: parked, to: live)
    }

    private static func mark(_ folder: URL, as profile: Profile) throws {
        try profile.id.write(to: folder.appending(path: markerName), atomically: true, encoding: .utf8)
    }

    private static func markedProfileID(of folder: URL) -> String? {
        try? String(contentsOf: folder.appending(path: markerName), encoding: .utf8)
    }

    private static var runningInstances: [NSRunningApplication] {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
    }
}

enum SwitchError: LocalizedError {
    case claudeDidNotQuit
    case claudeNotInstalled
    case slotOccupied(String)
    case strayDataFolder(String)

    var errorDescription: String? {
        switch self {
        case .claudeDidNotQuit:
            "Claude didn't quit. Close any open dialogs in Claude and try again."
        case .claudeNotInstalled:
            "Claude Desktop isn't installed in /Applications."
        case .slotOccupied(let folder):
            "\(folder) already exists. Rename or remove it, then switch again."
        case .strayDataFolder(let folder):
            "Both Claude and \(folder) exist in Application Support. Quit Claude, rename the one you don't need, then reopen this app."
        }
    }
}
