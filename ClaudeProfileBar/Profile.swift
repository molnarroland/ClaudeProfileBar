import Foundation

enum Profile: String, CaseIterable, Identifiable {
    case personal, work

    var id: String { rawValue }

    var title: String {
        switch self {
        case .personal: "Personal"
        case .work:     "Work"
        }
    }

    /// SF Symbol shown in the menu bar while this profile is active.
    var symbol: String {
        switch self {
        case .personal: "person.crop.circle"
        case .work:     "briefcase"
        }
    }

    /// Parked Claude Desktop folder name inside Application Support.
    var desktopFolderName: String { "Claude-\(title)" }

    /// Claude Code config directory as a plain path, no trailing slash.
    /// The exact same string goes into CLAUDE_CONFIG_DIR and the keychain lookup.
    var codeConfigPath: String { NSHomeDirectory() + "/.claude-\(rawValue)" }

    var codeConfigDir: URL { URL(filePath: codeConfigPath, directoryHint: .isDirectory) }
}
