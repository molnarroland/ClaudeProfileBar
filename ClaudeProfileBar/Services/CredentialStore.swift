import CryptoKit
import Foundation
import Security

/// Reads a profile's Claude Code sign-in token.
/// Read-only on purpose: refreshing the token here would replace the one Claude Code
/// saved and could sign Claude Code out.
enum CredentialStore {
    struct Credentials {
        let accessToken: String
        let expiresAt: Date

        var isExpired: Bool { expiresAt <= .now }
    }

    enum Failure: Error {
        case notSignedIn
    }

    static func read(for profile: Profile) throws -> Credentials {
        let keychainCopy = try keychainData(service: keychainServiceName(for: profile))
        let fileCopy = try? Data(contentsOf: profile.codeConfigDirectory.appending(path: ".credentials.json"))
        guard let data = keychainCopy ?? fileCopy else { throw Failure.notSignedIn }
        return try decode(data)
    }

    /// Claude Code names its keychain item "Claude Code-credentials" for the default
    /// ~/.claude folder. With CLAUDE_CONFIG_DIR set it appends "-" plus the first
    /// 8 hex characters of the SHA-256 of that folder path.
    static func keychainServiceName(for profile: Profile) -> String {
        let digest = SHA256.hash(data: Data(profile.codeConfigPath.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return "Claude Code-credentials-\(hex.prefix(8))"
    }

    // MARK: Private

    /// Shape of the JSON Claude Code stores, trimmed to the fields we need.
    private struct StoredCredentials: Decodable {
        struct OAuth: Decodable {
            let accessToken: String
            let expiresAt: Double   // milliseconds since 1970
        }
        let claudeAiOauth: OAuth
    }

    private static func decode(_ data: Data) throws -> Credentials {
        let oauth = try JSONDecoder().decode(StoredCredentials.self, from: data).claudeAiOauth
        return Credentials(
            accessToken: oauth.accessToken,
            expiresAt: Date(timeIntervalSince1970: oauth.expiresAt / 1000)
        )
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
