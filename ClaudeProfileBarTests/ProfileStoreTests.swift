import Foundation
import Testing

/// The saved profile list, using throwaway UserDefaults and a temporary Desktop folder.
/// Serialized because each test clears the same defaults suite.
@MainActor
@Suite(.serialized)
struct ProfileStoreTests {
    private static let suiteName = "ClaudeProfileBarTests"

    private let defaults: UserDefaults
    private let root: TemporaryFolder
    /// Not a name anyone's real profile has, so no Claude Code folder exists for it.
    private let unusedName = "Test \(UUID().uuidString.prefix(8))"

    init() throws {
        defaults = try #require(UserDefaults(suiteName: Self.suiteName))
        defaults.removePersistentDomain(forName: Self.suiteName)
        root = try TemporaryFolder()
    }

    private func makeStore() -> ProfileStore {
        ProfileStore(defaults: defaults, desktopRoot: root.url)
    }

    private func add(_ name: String, to store: ProfileStore) throws -> Profile {
        try store.add(name: name, kind: .work, symbol: "briefcase")
    }

    @Test func startsWithPersonalAndWork() {
        let store = makeStore()

        #expect(store.profiles == Profile.defaults)
        #expect(store.active == ActiveProfiles("personal"))
        #expect(store.switchScope == .both)
    }

    @Test func remembersChanges() throws {
        let store = makeStore()
        let added = try add(unusedName, to: store)
        store.setActive(added.id, in: [.code])
        store.switchScope = .desktop

        let reloaded = makeStore()

        #expect(reloaded.profiles == store.profiles)
        #expect(reloaded.active == ActiveProfiles(desktop: "personal", code: added.id))
        #expect(reloaded.switchScope == .desktop)
    }

    @Test func renamingKeepsTheFolders() throws {
        let store = makeStore()
        let added = try add(unusedName, to: store)

        store.update(added.id, name: "Renamed", kind: .personal, symbol: "house")

        let renamed = try #require(store.profile(added.id))
        #expect(renamed.name == "Renamed")
        #expect(renamed.desktopFolderName == added.desktopFolderName)
        #expect(renamed.codeConfigPath == added.codeConfigPath)
    }

    @Test func keepsActiveProfiles() {
        let store = makeStore()
        store.setActive("work", in: [.code])

        store.remove("personal")
        store.remove("work")

        #expect(store.profiles.count == 2)
    }

    @Test func rejectsFoldersAnotherProfileUses() {
        let store = makeStore()

        #expect(throws: ProfileStore.EditError.self) { try add("PERSONAL", to: store) }
    }

    @Test func rejectsClaudesOwnFolders() {
        let store = makeStore()

        #expect(throws: ProfileStore.EditError.self) { try add("3p", to: store) }
    }

    @Test func rejectsAFolderTheAppDidNotMake() throws {
        let store = makeStore()
        let folder = try #require(Profile.new(name: unusedName, kind: .work, symbol: "briefcase")).desktopFolderName
        try root.makeFolder(folder, contents: "someone else's")

        #expect(throws: ProfileStore.EditError.self) { try add(unusedName, to: store) }
    }

    @Test func reusesAFolderTheAppParked() throws {
        let store = makeStore()
        let first = try add(unusedName, to: store)
        // Parking marks the folder as this app's.
        try root.makeFolder("Claude", contents: "its data")
        try ClaudeDesktop.swapDataFolder(from: first, to: Profile.defaults[0], in: root.url)
        store.remove(first.id)

        let again = try add(unusedName, to: store)

        #expect(again.desktopFolderName == first.desktopFolderName)
    }
}
