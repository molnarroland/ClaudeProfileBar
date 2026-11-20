import AppKit

/// Points Claude Code (the CLI) at a profile's config directory.
///
/// Claude Code reads its settings, history and login from CLAUDE_CONFIG_DIR.
/// The app writes the active directory to a pointer file, and a `claude` shell
/// function (installed into ~/.zshrc) reads it on every run, so terminals that
/// are already open follow a switch too.
@MainActor
enum ClaudeCode {
    static let pointerFile = URL.homeDirectory.appending(path: ".config/claude-profile/active")
    static let defaultConfigDirectory = URL.homeDirectory.appending(path: ".claude")
    static let defaultConfigFile = URL.homeDirectory.appending(path: ".claude.json")

    /// Makes `profile` the one Claude Code uses: writes the pointer file for the shell
    /// function, and sets the launchd environment for apps opened afterwards (VS Code, JetBrains).
    static func activate(_ profile: Profile) throws {
        let fileManager = FileManager.default
        try fileManager.createDirectory(at: profile.codeConfigDirectory, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: pointerFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try profile.codeConfigPath.write(to: pointerFile, atomically: true, encoding: .utf8)

        let launchctl = Process()
        launchctl.executableURL = URL(filePath: "/bin/launchctl")
        launchctl.arguments = ["setenv", "CLAUDE_CONFIG_DIR", profile.codeConfigPath]
        try? launchctl.run()
    }

    /// Copies the existing ~/.claude setup into the profile's directory, once.
    /// With CLAUDE_CONFIG_DIR set, Claude Code keeps .claude.json inside that directory.
    static func seed(_ profile: Profile) throws {
        let fileManager = FileManager.default
        let destination = profile.codeConfigDirectory

        if !fileManager.fileExists(atPath: destination.path),
           fileManager.fileExists(atPath: defaultConfigDirectory.path) {
            try fileManager.copyItem(at: defaultConfigDirectory, to: destination)
        }
        try fileManager.createDirectory(at: destination, withIntermediateDirectories: true)

        let jsonDestination = destination.appending(path: ".claude.json")
        if fileManager.fileExists(atPath: defaultConfigFile.path),
           !fileManager.fileExists(atPath: jsonDestination.path) {
            try fileManager.copyItem(at: defaultConfigFile, to: jsonDestination)
        }
    }

    // MARK: Shell hook

    private static let hookStartMarker = "# >>> claude-profile-bar >>>"

    private static let shellHook = """

        \(hookStartMarker)
        # Claude Code follows the profile picked in Claude Profile Bar
        claude() {
          local dir
          dir="$(cat ~/.config/claude-profile/active 2>/dev/null)"
          CLAUDE_CONFIG_DIR="${dir:-$HOME/.claude}" command claude "$@"
        }
        # <<< claude-profile-bar <<<

        """

    /// Appends the `claude` function to ~/.zshrc if it isn't there yet.
    /// Appends rather than rewrites, so a symlinked dotfile stays a symlink.
    static func installShellHook() throws {
        let zshrc = URL.homeDirectory.appending(path: ".zshrc")
        let existing = (try? String(contentsOf: zshrc, encoding: .utf8)) ?? ""
        guard !existing.contains(hookStartMarker) else { return }

        if !FileManager.default.fileExists(atPath: zshrc.path) {
            FileManager.default.createFile(atPath: zshrc.path, contents: nil)
        }
        let handle = try FileHandle(forWritingTo: zshrc)
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(shellHook.utf8))
    }

    // MARK: Sign-in

    /// Opens Terminal running `claude /login` against this profile's folder, so the
    /// sign-in lands in the profile's own keychain item. Uses `command claude` to skip
    /// the shell function, which would pick the *active* profile instead.
    static func openSignIn(for profile: Profile) {
        let script = FileManager.default.temporaryDirectory
            .appending(path: "claude-signin-\(profile.id).command")
        // Single-quoted so a profile name can't run anything in the shell.
        let quotedName = "'" + profile.name.replacing("'", with: "'\\''") + "'"
        let body = """
            #!/bin/zsh -l
            echo "Signing in Claude Code for the profile" \(quotedName)". Type /login if it doesn't start."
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
}
