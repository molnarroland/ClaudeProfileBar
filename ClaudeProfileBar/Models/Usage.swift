import Foundation

/// One rate-limit window, e.g. the 5-hour session or the 7-day week.
struct UsageWindow: Decodable, Equatable {
    /// Percent of the limit used, 0–100.
    let utilization: Double
    let resetsAt: Date?

    init(utilization: Double, resetsAt: Date?) {
        self.utilization = utilization
        self.resetsAt = resetsAt
    }

    /// Utilization as 0...1, clamped, for drawing.
    var fraction: Double { min(max(utilization, 0), 100) / 100 }

    var percentText: String { "\(Int(utilization.rounded()))%" }

    var isNearLimit: Bool { utilization >= 90 }

    // MARK: Decoding

    private enum CodingKeys: String, CodingKey {
        case utilization
        case resetsAt = "resets_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        utilization = try container.decode(Double.self, forKey: .utilization)
        resetsAt = try container.decodeIfPresent(String.self, forKey: .resetsAt)
            .flatMap(Self.parseDate)
    }

    /// The API sends ISO 8601 dates, sometimes with fractional seconds.
    private static func parseDate(_ text: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: text) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: text)
    }
}

/// The response of the usage endpoint: every limit window for one account.
struct UsageReport: Decodable, Equatable {
    let fiveHour: UsageWindow?
    let sevenDay: UsageWindow?
    let sevenDayOpus: UsageWindow?

    init(fiveHour: UsageWindow?, sevenDay: UsageWindow?, sevenDayOpus: UsageWindow? = nil) {
        self.fiveHour = fiveHour
        self.sevenDay = sevenDay
        self.sevenDayOpus = sevenDayOpus
    }

    private enum CodingKeys: String, CodingKey {
        case fiveHour = "five_hour"
        case sevenDay = "seven_day"
        case sevenDayOpus = "seven_day_opus"
    }
}

/// What the app knows about one profile's usage right now.
struct ProfileUsage: Equatable {
    /// Last good reading. Kept when a later refresh fails, so the bars don't empty.
    var report: UsageReport?
    var fetchedAt: Date?
    /// Shown under the profile's side of the bars when something needs attention.
    var note: String?
    /// True when the user has to sign in to Claude Code again; shows a "Sign in…" button.
    var needsSignIn = false
    /// Subscription plan saved with the Claude Code sign-in, e.g. "Pro" or "Max".
    /// Nil when Claude Code didn't save one; the badge is then left out.
    var plan: String?

    /// Display name for the subscription type Claude Code stores ("max" → "Max").
    static func planName(_ subscriptionType: String?) -> String? {
        guard let type = subscriptionType?.trimmingCharacters(in: .whitespaces), !type.isEmpty else { return nil }
        return type.prefix(1).uppercased() + type.dropFirst()
    }
}
