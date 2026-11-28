import Foundation
import Testing

/// Swapping and recovering Claude Desktop's data folders, always inside a temporary folder.
@MainActor
struct DesktopFolderTests {
    private let personal = Profile.defaults[0]
    private let work = Profile.defaults[1]
    private let root: TemporaryFolder

    init() throws {
        root = try TemporaryFolder()
    }

    private func swap(from current: Profile, to target: Profile) throws {
        try ClaudeDesktop.swapDataFolder(from: current, to: target, in: root.url)
    }

    private func recover(saved: Profile) throws -> Profile {
        try ClaudeDesktop.recover(saved: saved, among: Profile.defaults, in: root.url)
    }

    // MARK: Swapping

    @Test func swapsThereAndBack() throws {
        try root.makeFolder("Claude", contents: "personal data")
        try root.makeFolder(work.desktopFolderName, contents: "work data")

        try swap(from: personal, to: work)
        #expect(root.contents(of: "Claude") == "work data")
        #expect(root.contents(of: personal.desktopFolderName) == "personal data")
        #expect(!root.exists(work.desktopFolderName))

        try swap(from: work, to: personal)
        #expect(root.contents(of: "Claude") == "personal data")
        #expect(root.contents(of: work.desktopFolderName) == "work data")
    }

    @Test func neverUsedTargetLeavesNoLiveFolder() throws {
        try root.makeFolder("Claude", contents: "personal data")

        try swap(from: personal, to: work)

        #expect(!root.exists("Claude"))
        #expect(root.contents(of: personal.desktopFolderName) == "personal data")
    }

    @Test func neverOverwritesAParkedFolder() throws {
        try root.makeFolder("Claude", contents: "live data")
        try root.makeFolder(personal.desktopFolderName, contents: "parked data")

        #expect(throws: SwitchError.self) { try swap(from: personal, to: work) }

        #expect(root.contents(of: "Claude") == "live data")
        #expect(root.contents(of: personal.desktopFolderName) == "parked data")
    }

    @Test func rollsBackWhenTheTargetCannotMoveIn() throws {
        try root.makeFolder("Claude", contents: "personal data")
        try root.makeFile(work.desktopFolderName)   // a file can't take a marker, so the move fails

        #expect(throws: (any Error).self) { try swap(from: personal, to: work) }

        #expect(root.contents(of: "Claude") == "personal data")
        #expect(!root.exists(personal.desktopFolderName))
    }

    // MARK: Recovering

    @Test func adoptsAnUnmarkedExistingSetup() throws {
        try root.makeFolder("Claude", contents: "personal data")
        try root.makeFolder(work.desktopFolderName, contents: "work data")

        #expect(try recover(saved: personal) == personal)

        #expect(ClaudeDesktop.isMarked(root.url.appending(path: "Claude")))
        #expect(root.contents(of: "Claude") == "personal data")
    }

    @Test func markerWinsOverAStaleSavedProfile() throws {
        try root.makeFolder("Claude", contents: "personal data")
        try root.makeFolder(work.desktopFolderName, contents: "work data")
        try swap(from: personal, to: work)

        // As if the app stopped before saving that Work is now live.
        #expect(try recover(saved: personal) == work)
    }

    @Test func restoresAParkedFolderWhenNothingReplacedIt() throws {
        try root.makeFolder("Claude", contents: "personal data")
        try swap(from: personal, to: work)

        #expect(try recover(saved: personal) == personal)

        #expect(root.contents(of: "Claude") == "personal data")
        #expect(!root.exists(personal.desktopFolderName))
    }

    @Test func leavesBothFoldersWhenItCannotTellWhichToKeep() throws {
        try root.makeFolder("Claude", contents: "fresh data")
        try root.makeFolder(personal.desktopFolderName, contents: "personal data")

        #expect(throws: SwitchError.self) { try recover(saved: personal) }

        #expect(root.contents(of: "Claude") == "fresh data")
        #expect(root.contents(of: personal.desktopFolderName) == "personal data")
    }

    @Test func doesNothingBeforeClaudeHasCreatedAFolder() throws {
        #expect(try recover(saved: work) == work)
        #expect(!root.exists("Claude"))
    }
}
