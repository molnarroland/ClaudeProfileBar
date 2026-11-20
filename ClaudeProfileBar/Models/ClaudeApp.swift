import Foundation

/// The two Claude apps a profile can be active in.
enum ClaudeApp: String, CaseIterable, Identifiable {
    case desktop
    case code

    var id: String { rawValue }

    var title: String {
        switch self {
        case .desktop: "Desktop"
        case .code:    "Code"
        }
    }

    var fullName: String {
        switch self {
        case .desktop: "Claude Desktop"
        case .code:    "Claude Code"
        }
    }

    var symbol: String {
        switch self {
        case .desktop: "macwindow"
        case .code:    "terminal"
        }
    }
}

/// Which apps a switch applies to. Picked at the bottom of the panel.
enum SwitchScope: String, CaseIterable, Identifiable {
    case both
    case desktop
    case code

    var id: String { rawValue }

    var apps: Set<ClaudeApp> {
        switch self {
        case .both:    [.desktop, .code]
        case .desktop: [.desktop]
        case .code:    [.code]
        }
    }

    var title: String {
        switch self {
        case .both:    "Both"
        case .desktop: ClaudeApp.desktop.title
        case .code:    ClaudeApp.code.title
        }
    }

    /// Icon for the picker segment; nil for Both, which is shown as text.
    var symbol: String? {
        switch self {
        case .both:    nil
        case .desktop: ClaudeApp.desktop.symbol
        case .code:    ClaudeApp.code.symbol
        }
    }

    /// "Claude Desktop and Claude Code", "Claude Desktop", "Claude Code".
    var fullName: String {
        switch self {
        case .both:    "Claude Desktop and Claude Code"
        case .desktop: ClaudeApp.desktop.fullName
        case .code:    ClaudeApp.code.fullName
        }
    }
}

/// Which profile each Claude app is using. Usually the same one,
/// but switching with a scope of Desktop or Code alone splits them.
struct ActiveProfiles: Equatable {
    var desktop: Profile.ID
    var code: Profile.ID

    init(desktop: Profile.ID, code: Profile.ID) {
        self.desktop = desktop
        self.code = code
    }

    /// The same profile in both apps.
    init(_ id: Profile.ID) {
        self.init(desktop: id, code: id)
    }

    subscript(app: ClaudeApp) -> Profile.ID {
        get { app == .desktop ? desktop : code }
        set {
            if app == .desktop { desktop = newValue } else { code = newValue }
        }
    }

    /// The apps that use this profile; empty when it's not active anywhere.
    func apps(using id: Profile.ID) -> Set<ClaudeApp> {
        Set(ClaudeApp.allCases.filter { self[$0] == id })
    }

    func contains(_ id: Profile.ID) -> Bool { desktop == id || code == id }

    /// True when Desktop and Code use different profiles.
    var isSplit: Bool { desktop != code }
}
