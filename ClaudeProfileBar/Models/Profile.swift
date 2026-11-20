import AppKit
import SwiftUI

/// Which side of the panel a profile belongs to.
enum ProfileKind: String, Codable, CaseIterable, Identifiable {
    case personal
    case work

    var id: String { rawValue }

    var title: String {
        switch self {
        case .personal: "Personal"
        case .work:     "Work"
        }
    }

    /// Colour of this side of every usage bar, and of its profiles' icons.
    var tint: Color {
        switch self {
        case .personal: .blue
        case .work:     .orange
        }
    }

    /// Symbol for the group's heading in Options.
    var groupSymbol: String {
        switch self {
        case .personal: "person.2"
        case .work:     "building.2"
        }
    }

    var defaultSymbol: String {
        switch self {
        case .personal: "person.crop.circle"
        case .work:     "briefcase"
        }
    }
}

/// One Claude account: a Claude Desktop data folder plus a Claude Code config folder.
///
/// The folder names are fixed when the profile is created and never change afterwards,
/// so renaming a profile can't lose its sign-ins.
struct Profile: Codable, Hashable, Identifiable {
    let id: String
    var name: String
    var kind: ProfileKind
    /// SF Symbol shown in the menu bar, on the panel and in Options.
    var symbol: String
    /// Name of the Claude Desktop data folder while this profile is parked (not active)
    /// inside ~/Library/Application Support, e.g. "Claude-SideProject".
    let desktopFolderName: String
    /// Claude Code config directory, as a plain path with no trailing slash.
    /// The exact same string goes into CLAUDE_CONFIG_DIR and into the keychain
    /// lookup, so it must never change shape.
    let codeConfigPath: String

    var tint: Color { kind.tint }

    var codeConfigDirectory: URL { URL(filePath: codeConfigPath, directoryHint: .isDirectory) }

    /// Code folder for display, with the home folder shortened to ~.
    var displayCodeConfigPath: String {
        let home = NSHomeDirectory()
        return codeConfigPath.hasPrefix(home) ? "~" + codeConfigPath.dropFirst(home.count) : codeConfigPath
    }

    // MARK: Creating

    /// A new profile whose folders are named after it:
    /// "Side project" → Claude-SideProject and ~/.claude-sideproject.
    /// Returns nil when the name has no letters or digits to build folder names from.
    static func new(name: String, kind: ProfileKind, symbol: String) -> Profile? {
        let words = name
            .folding(options: [.diacriticInsensitive, .widthInsensitive], locale: .current)
            .split { !($0.isASCII && ($0.isLetter || $0.isNumber)) }
        guard !words.isEmpty else { return nil }

        let camel = words.map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined()
        let lower = words.joined().lowercased()
        return Profile(
            id: UUID().uuidString,
            name: name,
            kind: kind,
            symbol: symbol,
            desktopFolderName: "Claude-\(camel)",
            codeConfigPath: NSHomeDirectory() + "/.claude-\(lower)"
        )
    }

    /// The two profiles the app starts with. Their ids and folders match the
    /// earlier two-profile version of the app, so existing setups carry over.
    static let defaults: [Profile] = [
        Profile(id: "personal", name: "Personal", kind: .personal, symbol: "person.crop.circle",
                desktopFolderName: "Claude-Personal", codeConfigPath: NSHomeDirectory() + "/.claude-personal"),
        Profile(id: "work", name: "Work", kind: .work, symbol: "briefcase",
                desktopFolderName: "Claude-Work", codeConfigPath: NSHomeDirectory() + "/.claude-work"),
    ]

    /// Symbols offered in the editor's icon grid.
    static let suggestedSymbols = [
        "person.crop.circle", "house", "heart", "star", "flask", "book",
        "leaf", "globe", "briefcase", "building.2", "laptopcomputer", "hammer",
    ]

    static func isValidSymbol(_ name: String) -> Bool {
        !name.isEmpty && NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil
    }
}
