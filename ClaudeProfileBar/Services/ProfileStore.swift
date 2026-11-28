import Foundation

/// The list of profiles, which one each app is using, and which account each side of the panel shows.
/// Everything is saved to UserDefaults as soon as it changes.
@MainActor
final class ProfileStore: ObservableObject {
    @Published private(set) var profiles: [Profile] { didSet { save() } }
    /// The profile each app uses.
    @Published private(set) var active: ActiveProfiles { didSet { save() } }
    /// Which apps clicking a profile switches. Picked at the bottom of the panel.
    @Published var switchScope: SwitchScope { didSet { save() } }
    /// Which account each side of the bars shows. Picked in the account chooser.
    @Published private var shownIDs: [ProfileKind: Profile.ID] { didSet { save() } }

    private enum DefaultsKey {
        static let profiles = "profiles"
        static let activeProfile = "activeProfile"   // Claude Desktop's; same key the two-profile version used
        static let activeCodeProfile = "activeCodeProfile"
        static let switchScope = "switchScope"
        static let shown = "shownProfiles"
    }

    private let defaults: UserDefaults
    /// Where Claude Desktop's data folders live.
    private let desktopRoot: URL

    init(defaults: UserDefaults = .standard, desktopRoot: URL = ClaudeDesktop.applicationSupport) {
        self.defaults = defaults
        self.desktopRoot = desktopRoot
        let saved = defaults.data(forKey: DefaultsKey.profiles)
            .flatMap { try? JSONDecoder().decode([Profile].self, from: $0) }
        let profiles = saved.flatMap { $0.isEmpty ? nil : $0 } ?? Profile.defaults
        self.profiles = profiles

        func savedID(_ key: String) -> Profile.ID? {
            defaults.string(forKey: key).flatMap { id in profiles.contains { $0.id == id } ? id : nil }
        }
        let desktopID = savedID(DefaultsKey.activeProfile) ?? profiles[0].id
        // Before Code could be switched on its own, it always followed Desktop.
        active = ActiveProfiles(desktop: desktopID, code: savedID(DefaultsKey.activeCodeProfile) ?? desktopID)
        switchScope = defaults.string(forKey: DefaultsKey.switchScope).flatMap(SwitchScope.init) ?? .both

        let savedShown = (defaults.dictionary(forKey: DefaultsKey.shown) as? [String: String]) ?? [:]
        shownIDs = Dictionary(uniqueKeysWithValues: savedShown.compactMap { key, value in
            ProfileKind(rawValue: key).map { ($0, value) }
        })
    }

    // MARK: Reading

    /// The profile `app` uses.
    func activeProfile(_ app: ClaudeApp) -> Profile { profile(active[app]) ?? profiles[0] }

    func profile(_ id: Profile.ID) -> Profile? { profiles.first { $0.id == id } }

    func group(_ kind: ProfileKind) -> [Profile] { profiles.filter { $0.kind == kind } }

    /// The account a side of the bars shows: the one picked in the chooser if it still
    /// belongs to that side, else an active profile if one does (Desktop's first), else the side's first.
    func shown(_ kind: ProfileKind) -> Profile? {
        let group = group(kind)
        if let id = shownIDs[kind], let picked = group.first(where: { $0.id == id }) { return picked }
        return group.first { $0.id == active.desktop } ?? group.first { $0.id == active.code } ?? group.first
    }

    /// `shown(_:)` for both sides; a side with no profiles is left out.
    var shownByKind: [ProfileKind: Profile] {
        Dictionary(uniqueKeysWithValues: ProfileKind.allCases.compactMap { kind in shown(kind).map { (kind, $0) } })
    }

    // MARK: Changing

    /// Records that `apps` now use this profile.
    func setActive(_ id: Profile.ID, in apps: Set<ClaudeApp>) {
        guard let profile = profile(id) else { return }
        for app in apps { active[app] = id }
        shownIDs[profile.kind] = id
    }

    func show(_ id: Profile.ID) {
        guard let profile = profile(id) else { return }
        shownIDs[profile.kind] = id
    }

    enum EditError: LocalizedError {
        case noUsableName
        case foldersTaken(String)
        case folderNotOurs(String)

        var errorDescription: String? {
            switch self {
            case .noUsableName:
                "The name needs at least one letter or digit."
            case .foldersTaken(let other):
                "\(other) already uses folders with this name. Pick a different name."
            case .folderNotOurs(let folder):
                "\(folder) belongs to something else. Pick a different name."
            }
        }
    }

    /// Adds a profile whose folders are named after it. If those folders already exist
    /// on disk from a removed profile, the new one picks up their sign-ins.
    @discardableResult
    func add(name: String, kind: ProfileKind, symbol: String) throws -> Profile {
        guard let profile = Profile.new(name: name, kind: kind, symbol: symbol) else { throw EditError.noUsableName }
        // Folder names are compared case-insensitively, like the Mac's file system does.
        if let clash = profiles.first(where: {
            $0.desktopFolderName.lowercased() == profile.desktopFolderName.lowercased()
                || $0.codeConfigPath.lowercased() == profile.codeConfigPath.lowercased()
        }) {
            throw EditError.foldersTaken(clash.name)
        }
        if isForeignDesktopFolder(profile) { throw EditError.folderNotOurs(profile.desktopFolderName) }
        profiles.append(profile)
        return profile
    }

    /// True when the profile's Desktop folder is Claude's own, or exists without being one
    /// this app made. Folders parked by earlier versions have no marker, but they do
    /// come with a Claude Code folder of the same name.
    private func isForeignDesktopFolder(_ profile: Profile) -> Bool {
        if ClaudeDesktop.reservedFolderNames.contains(profile.desktopFolderName.lowercased()) { return true }
        let fileManager = FileManager.default
        let folder = desktopRoot.appending(path: profile.desktopFolderName)
        return fileManager.fileExists(atPath: folder.path)
            && !ClaudeDesktop.isMarked(folder)
            && !fileManager.fileExists(atPath: profile.codeConfigPath)
    }

    /// Changes name, type and icon. The folders keep their original names.
    func update(_ id: Profile.ID, name: String, kind: ProfileKind, symbol: String) {
        guard let index = profiles.firstIndex(where: { $0.id == id }) else { return }
        profiles[index].name = name
        profiles[index].symbol = symbol
        if profiles[index].kind != kind {
            profiles[index].kind = kind
            if active.contains(id) { shownIDs[kind] = id }
        }
    }

    /// Takes a profile off the list. Its folders stay on disk. A profile active in either app can't be removed.
    func remove(_ id: Profile.ID) {
        guard !active.contains(id) else { return }
        profiles.removeAll { $0.id == id }
    }

    // MARK: Saving

    private func save() {
        if let data = try? JSONEncoder().encode(profiles) {
            defaults.set(data, forKey: DefaultsKey.profiles)
        }
        defaults.set(active.desktop, forKey: DefaultsKey.activeProfile)
        defaults.set(active.code, forKey: DefaultsKey.activeCodeProfile)
        defaults.set(switchScope.rawValue, forKey: DefaultsKey.switchScope)
        defaults.set(Dictionary(uniqueKeysWithValues: shownIDs.map { ($0.key.rawValue, $0.value) }), forKey: DefaultsKey.shown)
    }
}
