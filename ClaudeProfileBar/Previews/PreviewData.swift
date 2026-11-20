import Foundation

/// Sample profiles and usage readings for SwiftUI previews.
enum PreviewData {
    // MARK: Profiles

    static let personal = Profile.defaults[0]
    static let work = Profile.defaults[1]
    static let sideProject = Profile(
        id: "side", name: "Side project", kind: .personal, symbol: "flask",
        desktopFolderName: "Claude-SideProject", codeConfigPath: NSHomeDirectory() + "/.claude-sideproject"
    )
    static let profiles = [personal, sideProject, work]

    // MARK: Readings

    static func window(_ percent: Double, hours: Double) -> UsageWindow {
        UsageWindow(utilization: percent, resetsAt: .now.addingTimeInterval(hours * 3600))
    }

    // MARK: One profile

    static let signedIn = ProfileUsage(
        report: UsageReport(fiveHour: window(42, hours: 2), sevenDay: window(18, hours: 72)),
        fetchedAt: .now,
        plan: "Pro"
    )

    static let busySide = ProfileUsage(
        report: UsageReport(fiveHour: window(63, hours: 0.8), sevenDay: window(35, hours: 96)),
        fetchedAt: .now,
        plan: "Max"
    )

    static let busyWork = ProfileUsage(
        report: UsageReport(fiveHour: window(7, hours: 4), sevenDay: window(81, hours: 120)),
        fetchedAt: .now,
        plan: "Team"
    )

    static let notSignedIn = ProfileUsage(
        note: "Not signed in to Claude Code in this profile.",
        needsSignIn: true
    )

    static let expired = ProfileUsage(
        report: busyWork.report,
        fetchedAt: .now.addingTimeInterval(-3 * 3600),
        note: "Sign-in expired. Run claude in this profile to refresh it.",
        needsSignIn: true
    )

    static let rateLimited = ProfileUsage(
        report: signedIn.report,
        fetchedAt: .now.addingTimeInterval(-600),
        note: "Rate-limited, retrying later."
    )

    // MARK: Several profiles

    static let threeAccounts: [Profile.ID: ProfileUsage] = [
        personal.id: signedIn,
        sideProject.id: busySide,
        work.id: busyWork,
    ]

    static let workSignedOut: [Profile.ID: ProfileUsage] = [
        personal.id: signedIn,
        sideProject.id: busySide,
        work.id: notSignedIn,
    ]

    static let withOpusLimit: [Profile.ID: ProfileUsage] = [
        personal.id: ProfileUsage(
            report: UsageReport(fiveHour: window(93, hours: 1), sevenDay: window(64, hours: 30), sevenDayOpus: window(40, hours: 30)),
            fetchedAt: .now
        ),
        work.id: ProfileUsage(
            report: UsageReport(fiveHour: window(12, hours: 4), sevenDay: window(35, hours: 100), sevenDayOpus: window(97, hours: 100)),
            fetchedAt: .now
        ),
    ]
}
