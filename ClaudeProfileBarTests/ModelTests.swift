import Foundation
import Testing

struct ProfileNamingTests {
    private func profile(_ name: String) -> Profile? {
        Profile.new(name: name, kind: .personal, symbol: "house")
    }

    @Test(arguments: [
        ("Side project", "Claude-SideProject", "/.claude-sideproject"),
        ("  café—2 ", "Claude-Cafe2", "/.claude-cafe2"),
        ("../x", "Claude-X", "/.claude-x"),
    ])
    func buildsFolderNames(name: String, desktop: String, codeSuffix: String) throws {
        let profile = try #require(profile(name))

        #expect(profile.desktopFolderName == desktop)
        #expect(profile.codeConfigPath == NSHomeDirectory() + codeSuffix)
    }

    @Test(arguments: ["", "   ", "—!", "Проект"])
    func needsALetterOrDigit(name: String) {
        #expect(profile(name) == nil)
    }
}

struct KeychainNameTests {
    /// The expected suffix is the start of `printf %s <path> | shasum -a 256`.
    @MainActor
    @Test func appendsAHashOfTheConfigPath() {
        let profile = Profile(id: "x", name: "X", kind: .personal, symbol: "house",
                              desktopFolderName: "Claude-X", codeConfigPath: "/Users/example/.claude-personal")

        #expect(CredentialStore.keychainServiceName(for: profile) == "Claude Code-credentials-5034c31c")
    }
}

struct UsageDecodingTests {
    private func decode(_ json: String) throws -> UsageReport {
        try JSONDecoder().decode(UsageReport.self, from: Data(json.utf8))
    }

    @Test func readsEveryWindow() throws {
        let report = try decode("""
            {"five_hour": {"utilization": 42.4, "resets_at": "2026-01-01T12:00:00Z"},
             "seven_day": {"utilization": 91, "resets_at": "2026-01-01T12:00:00.500Z"},
             "seven_day_opus": {"utilization": 0, "resets_at": null}}
            """)
        let noon = Date(timeIntervalSince1970: 1_767_268_800)

        #expect(report.fiveHour?.percentText == "42%")
        #expect(report.fiveHour?.resetsAt == noon)
        #expect(report.sevenDay?.isNearLimit == true)
        let fractional = try #require(report.sevenDay?.resetsAt)
        #expect(abs(fractional.timeIntervalSince(noon) - 0.5) < 0.001)
        #expect(report.sevenDayOpus?.resetsAt == nil)
    }

    @Test func allowsMissingWindows() throws {
        let report = try decode(#"{"five_hour": null}"#)

        #expect(report == UsageReport(fiveHour: nil, sevenDay: nil))
    }

    @Test(arguments: [(-5.0, 0.0), (50, 0.5), (130, 1)])
    func clampsTheBarFraction(utilization: Double, fraction: Double) {
        #expect(UsageWindow(utilization: utilization, resetsAt: nil).fraction == fraction)
    }

    @Test func namesThePlan() {
        #expect(ProfileUsage.planName("max") == "Max")
        #expect(ProfileUsage.planName("  ") == nil)
        #expect(ProfileUsage.planName(nil) == nil)
    }
}
