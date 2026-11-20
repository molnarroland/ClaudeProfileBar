import Foundation

/// Polls the usage endpoint for every profile, every 5 minutes and on demand,
/// including profiles that aren't shown, so the account chooser always has numbers.
@MainActor
final class UsageMonitor: ObservableObject {
    @Published private(set) var usage: [Profile.ID: ProfileUsage] = [:]
    @Published private(set) var isRefreshing = false

    /// The endpoint behind Claude Code's /usage screen. Not a published API.
    private let endpoint = URL(string: "https://api.anthropic.com/api/oauth/usage")!
    private let refreshInterval: Duration = .seconds(300)
    private var pollingTask: Task<Void, Never>?

    private let store: ProfileStore

    init(store: ProfileStore) {
        self.store = store
        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refreshAll()
                try? await Task.sleep(for: self?.refreshInterval ?? .seconds(300))
            }
        }
    }

    /// Most recent successful reading across all profiles.
    var lastUpdated: Date? {
        store.profiles.compactMap { usage[$0.id]?.fetchedAt }.max()
    }

    func refreshAll() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        for profile in store.profiles {
            let previous = usage[profile.id] ?? ProfileUsage()
            usage[profile.id] = await fetchUsage(for: profile, keeping: previous)
        }
    }

    // MARK: Private

    private enum Note {
        static let signInExpired = "Sign-in expired. Run claude in this profile to refresh it."
        static let notSignedIn = "Not signed in to Claude Code in this profile."
        static let rateLimited = "Rate-limited, retrying later."
    }

    /// Fetches a fresh reading. On failure, keeps the previous numbers and sets a note.
    private func fetchUsage(for profile: Profile, keeping previous: ProfileUsage) async -> ProfileUsage {
        var result = previous
        result.needsSignIn = false

        do {
            let credentials = try CredentialStore.read(for: profile)
            result.plan = ProfileUsage.planName(credentials.subscriptionType) ?? previous.plan
            guard !credentials.isExpired else {
                result.note = Note.signInExpired
                result.needsSignIn = true
                return result
            }

            let (data, response) = try await URLSession.shared.data(for: request(token: credentials.accessToken))
            switch (response as? HTTPURLResponse)?.statusCode {
            case 200:
                result.report = try JSONDecoder().decode(UsageReport.self, from: data)
                result.fetchedAt = .now
                result.note = nil
            case 401:
                result.note = Note.signInExpired
                result.needsSignIn = true
            case 429:
                result.note = Note.rateLimited
            case let code:
                result.note = "Usage unavailable (HTTP \(code ?? 0))."
            }
        } catch CredentialStore.Failure.notSignedIn {
            result.note = Note.notSignedIn
            result.needsSignIn = true
        } catch {
            result.note = "Usage unavailable: \(error.localizedDescription)"
        }
        return result
    }

    private func request(token: String) -> URLRequest {
        var request = URLRequest(url: endpoint, timeoutInterval: 10)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        return request
    }
}
