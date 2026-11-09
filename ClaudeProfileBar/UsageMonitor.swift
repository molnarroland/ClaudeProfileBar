import AppKit

struct UsageWindow: Decodable {
    let utilization: Double          // percent used, 0–100
    let resetsAt: Date?

    enum CodingKeys: String, CodingKey { case utilization, resetsAt = "resets_at" }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        utilization = try c.decode(Double.self, forKey: .utilization)
        resetsAt = try c.decodeIfPresent(String.self, forKey: .resetsAt)
            .flatMap(Self.parseDate)
    }

    private static func parseDate(_ s: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: s) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: s)
    }
}

struct UsageReport: Decodable {
    let fiveHour: UsageWindow?
    let sevenDay: UsageWindow?
    let sevenDayOpus: UsageWindow?

    enum CodingKeys: String, CodingKey {
        case fiveHour = "five_hour", sevenDay = "seven_day", sevenDayOpus = "seven_day_opus"
    }
}

struct ProfileUsage {
    var report: UsageReport?         // last good reading, kept when a refresh fails
    var fetchedAt: Date?
    var note: String?                // shown under the bars when something needs attention
    var needsSignIn = false          // shows the "Sign in…" button
}

@MainActor
final class UsageMonitor: ObservableObject {
    @Published private(set) var usage: [Profile: ProfileUsage] = [:]
    @Published private(set) var isRefreshing = false

    private let endpoint = URL(string: "https://api.anthropic.com/api/oauth/usage")!
    private var loop: Task<Void, Never>?

    init() {
        loop = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refreshAll()
                try? await Task.sleep(for: .seconds(300))   // every 5 minutes
            }
        }
    }

    func refreshAll() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        for profile in Profile.allCases {
            usage[profile] = await fetch(profile, previous: usage[profile] ?? ProfileUsage())
        }
    }

    /// Opens Terminal running Claude Code against this profile's folder, so its
    /// sign-in is stored under the profile's keychain item. `command claude`
    /// skips the shell function, which would pick the *active* profile instead.
    static func openSignIn(for profile: Profile) {
        let script = FileManager.default.temporaryDirectory
            .appending(path: "claude-signin-\(profile.rawValue).command")
        let body = """
            #!/bin/zsh -l
            echo "Signing in Claude Code for the \(profile.title) profile. Type /login if it doesn't start."
            export CLAUDE_CONFIG_DIR='\(profile.codeConfigPath)'
            command claude /login

            """
        do {
            try body.write(to: script, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: script.path)
            NSWorkspace.shared.open(script)
        } catch {
            NSLog("Sign-in script failed: \(error)")
        }
    }

    private func fetch(_ profile: Profile, previous: ProfileUsage) async -> ProfileUsage {
        var result = previous
        result.needsSignIn = false
        do {
            let creds = try CredentialStore.read(for: profile)
            guard creds.expiresAt > .now else {
                result.note = "Sign-in expired. Run claude in this profile to refresh it."
                result.needsSignIn = true
                return result
            }

            var request = URLRequest(url: endpoint, timeoutInterval: 10)
            request.setValue("Bearer \(creds.accessToken)", forHTTPHeaderField: "Authorization")
            request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")

            let (data, response) = try await URLSession.shared.data(for: request)
            switch (response as? HTTPURLResponse)?.statusCode {
            case 200:
                result.report = try JSONDecoder().decode(UsageReport.self, from: data)
                result.fetchedAt = .now
                result.note = nil
            case 401:
                result.note = "Sign-in expired. Run claude in this profile to refresh it."
                result.needsSignIn = true
            case 429:
                result.note = "Rate-limited, retrying later."
            case let code:
                result.note = "Usage unavailable (HTTP \(code ?? 0))."
            }
        } catch CredentialStore.Failure.notSignedIn {
            result.note = "Not signed in to Claude Code in this profile."
            result.needsSignIn = true
        } catch {
            result.note = "Usage unavailable: \(error.localizedDescription)"
        }
        return result
    }
}
