import CryptoKit
import Foundation

/// Reads a profile's Claude Code sign-in token.
/// Read-only on purpose: refreshing the token here would replace the one Claude Code
/// saved and could sign Claude Code out.
enum CredentialStore {
    struct Credentials {
        let accessToken: String
        let expiresAt: Date
        /// e.g. "pro", "max", "team". Older sign-ins don't have it.
        let subscriptionType: String?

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
            let subscriptionType: String?
        }
        let claudeAiOauth: OAuth
    }

    private static func decode(_ data: Data) throws -> Credentials {
        let oauth = try JSONDecoder().decode(StoredCredentials.self, from: data).claudeAiOauth
        return Credentials(
            accessToken: oauth.accessToken,
            expiresAt: Date(timeIntervalSince1970: oauth.expiresAt / 1000),
            subscriptionType: oauth.subscriptionType
        )
    }

    /// Reads through /usr/bin/security instead of SecItemCopyMatching. Claude Code creates
    /// the item with that tool, so it's on the item's trusted-app list and reads without a
    /// prompt. Reading it directly would show a password prompt after every rebuild, and
    /// Touch ID can't answer those prompts for login-keychain items.
    private static func keychainData(service: String) throws -> Data? {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/security")
        process.arguments = ["find-generic-password", "-s", service, "-w"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        try process.run()
        let output = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        switch process.terminationStatus {
        case 0:  break
        case 44: return nil   // errSecItemNotFound
        default: throw NSError(domain: NSOSStatusErrorDomain, code: Int(process.terminationStatus))
        }
        // -w prints the secret followed by a newline.
        return output.last == UInt8(ascii: "\n") ? output.dropLast() : output
    }
}
