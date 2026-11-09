import AppKit

/// Modal dialogs. The app lives in the menu bar, so each one activates the app first
/// to make sure the dialog appears in front.
@MainActor
enum Alerts {
    static func show(_ title: String, _ message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        NSApp.activate()
        alert.runModal()
    }

    /// Asks before closing Claude Desktop for a switch. Returns false if the user cancels.
    static func confirmClosingDesktop() -> Bool {
        let alert = NSAlert()
        alert.messageText = "Claude Desktop is running"
        alert.informativeText = """
            It will be closed to switch profiles and reopened afterwards. \
            Save anything you're typing in it first.
            """
        alert.addButton(withTitle: "Close Claude and Switch")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate()
        return alert.runModal() == .alertFirstButtonReturn
    }

    /// First-run question. Returns nil if the user chose Quit.
    static func askWhichProfileIsSignedIn() -> Profile? {
        let alert = NSAlert()
        alert.messageText = "Which account is Claude signed in to right now?"
        alert.informativeText = """
            Claude Profile Bar will quit Claude Desktop, back up your Claude data \
            to a Claude-Backup folder in your home folder, and keep your current \
            sign-in as the profile you pick. The other profile starts signed out.
            """
        Profile.allCases.forEach { alert.addButton(withTitle: $0.title) }
        alert.addButton(withTitle: "Quit")
        NSApp.activate()

        let firstButton = NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
        let index = alert.runModal().rawValue - firstButton
        return Profile.allCases.indices.contains(index) ? Profile.allCases[index] : nil
    }
}
