import Foundation
import Security
import CryptoKit

/// Reads a profile's Claude Code sign-in token. Read-only: never writes or refreshes.
enum CredentialStore {
    struct Credentials {
        let accessToken: String
        let expiresAt: Date
    }

    enum Failure: Error { case notSignedIn }

    /// Claude Code names the keychain item "Claude Code-credentials" for the default
    /// ~/.claude folder, and adds "-" + the first 8 hex characters of the SHA-256 of
    /// the folder path when CLAUDE_CONFIG_DIR is set.
    static func keychainService(for profile: Profile) -> String {
        let digest = SHA256.hash(data: Data(profile.codeConfigPath.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return "Claude Code-credentials-\(hex.prefix(8))"
    }

    static func read(for profile: Profile) throws -> Credentials {
        let data = try keychainData(service: keychainService(for: profile))
            ?? (try? Data(contentsOf: profile.codeConfigDir
                    .appending(path: ".credentials.json")))   // file fallback
        guard let data else { throw Failure.notSignedIn }

        struct Stored: Decodable {
            struct OAuth: Decodable {
                let accessToken: String
                let expiresAt: Double          // milliseconds since 1970
            }
            let claudeAiOauth: OAuth
        }
        let oauth = try JSONDecoder().decode(Stored.self, from: data).claudeAiOauth
        return Credentials(accessToken: oauth.accessToken,
                           expiresAt: Date(timeIntervalSince1970: oauth.expiresAt / 1000))
    }

    private static func keychainData(service: String) throws -> Data? {
        let query: [String: Any] = [
            kSecClass as String:       kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnData as String:  true,
            kSecMatchLimit as String:  kSecMatchLimitOne,
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        switch status {
        case errSecSuccess:      return result as? Data
        case errSecItemNotFound: return nil
        default:                 throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
    }
}
