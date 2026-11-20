import AppKit

/// Controls Claude Desktop: quitting, relaunching, and swapping its data folder.
///
/// Claude Desktop has no profile picker, so a profile *is* a data folder.
/// The active profile's folder lives at ~/Library/Application Support/Claude;
/// the others are parked next to it under their own folder names, e.g. Claude-Work.
@MainActor
enum ClaudeDesktop {
    /// Check yours with:  osascript -e 'id of app "Claude"'
    static let bundleID = "com.anthropic.claudefordesktop"

    static let applicationSupport = URL.applicationSupportDirectory
    static let liveDataFolder = applicationSupport.appending(path: "Claude")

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

    static func launch() async throws {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            throw SwitchError.claudeNotInstalled
        }
        try await NSWorkspace.shared.openApplication(at: url, configuration: .init())
    }

    /// Parks the live folder under the current profile's name, then moves the target's folder into its place.
    /// If the target was never used there is nothing to move, and Claude starts at its sign-in screen.
    static func swapDataFolder(from current: Profile, to target: Profile) throws {
        let fileManager = FileManager.default
        let parked = applicationSupport.appending(path: current.desktopFolderName)
        let incoming = applicationSupport.appending(path: target.desktopFolderName)

        // Never overwrite a parked profile.
        if fileManager.fileExists(atPath: parked.path) {
            throw SwitchError.slotOccupied(parked.lastPathComponent)
        }
        if fileManager.fileExists(atPath: liveDataFolder.path) {
            try fileManager.moveItem(at: liveDataFolder, to: parked)
        }
        guard fileManager.fileExists(atPath: incoming.path) else { return }

        do {
            try fileManager.moveItem(at: incoming, to: liveDataFolder)
        } catch {
            try? fileManager.moveItem(at: parked, to: liveDataFolder)   // roll back
            throw error
        }
    }

    private static var runningInstances: [NSRunningApplication] {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
    }
}

enum SwitchError: LocalizedError {
    case claudeDidNotQuit
    case claudeNotInstalled
    case slotOccupied(String)

    var errorDescription: String? {
        switch self {
        case .claudeDidNotQuit:
            "Claude didn't quit. Close any open dialogs in Claude and try again."
        case .claudeNotInstalled:
            "Claude Desktop isn't installed in /Applications."
        case .slotOccupied(let folder):
            "\(folder) already exists. Rename or remove it, then switch again."
        }
    }
}
