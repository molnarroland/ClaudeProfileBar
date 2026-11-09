import SwiftUI

/// The two Claude accounts the app switches between.
/// The panel layout assumes exactly two: Personal on the left, Work on the right.
enum Profile: String, CaseIterable, Identifiable {
    case personal
    case work

    var id: String { rawValue }

    var title: String {
        switch self {
        case .personal: "Personal"
        case .work:     "Work"
        }
    }

    /// SF Symbol shown in the menu bar and on the profile button.
    var symbol: String {
        switch self {
        case .personal: "person.crop.circle"
        case .work:     "briefcase"
        }
    }

    /// Colour of this profile's half of every usage bar.
    var tint: Color {
        switch self {
        case .personal: .blue
        case .work:     .orange
        }
    }

    /// Name of this profile's Claude Desktop data folder while it is parked
    /// (not active) inside ~/Library/Application Support.
    var parkedDesktopFolderName: String { "Claude-\(title)" }

    /// Claude Code config directory, as a plain path with no trailing slash.
    /// The exact same string goes into CLAUDE_CONFIG_DIR and into the keychain
    /// lookup, so it must never change shape.
    var codeConfigPath: String { NSHomeDirectory() + "/.claude-\(rawValue)" }

    var codeConfigDirectory: URL { URL(filePath: codeConfigPath, directoryHint: .isDirectory) }
}
