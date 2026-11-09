import Foundation

/// Sample usage readings for SwiftUI previews.
enum PreviewData {
    static func window(_ percent: Double, hours: Double) -> UsageWindow {
        UsageWindow(utilization: percent, resetsAt: .now.addingTimeInterval(hours * 3600))
    }

    // MARK: One profile

    static let signedIn = ProfileUsage(
        report: UsageReport(fiveHour: window(42, hours: 2), sevenDay: window(18, hours: 72)),
        fetchedAt: .now
    )

    static let busyWork = ProfileUsage(
        report: UsageReport(fiveHour: window(7, hours: 4), sevenDay: window(81, hours: 120)),
        fetchedAt: .now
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

    // MARK: Both profiles

    static let bothSignedIn: [Profile: ProfileUsage] = [
        .personal: signedIn,
        .work: busyWork,
    ]

    static let workSignedOut: [Profile: ProfileUsage] = [
        .personal: signedIn,
        .work: notSignedIn,
    ]

    static let withOpusLimit: [Profile: ProfileUsage] = [
        .personal: ProfileUsage(
            report: UsageReport(fiveHour: window(93, hours: 1), sevenDay: window(64, hours: 30), sevenDayOpus: window(40, hours: 30)),
            fetchedAt: .now
        ),
        .work: ProfileUsage(
            report: UsageReport(fiveHour: window(12, hours: 4), sevenDay: window(35, hours: 100), sevenDayOpus: window(97, hours: 100)),
            fetchedAt: .now
        ),
    ]
}

