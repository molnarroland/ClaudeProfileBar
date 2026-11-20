import SwiftUI

/// Sign-in or error notes, each under its own side of the bars.
/// Shows a "Sign in…" button on a side whose Claude Code sign-in is missing or expired.
/// Renders nothing when both sides are fine.
struct ProfileNotesRow: View {
    /// The account each side shows, with its usage. Nil when the side has no profiles.
    let personal: (profile: Profile, usage: ProfileUsage?)?
    let work: (profile: Profile, usage: ProfileUsage?)?
    var signIn: (Profile) -> Void = { _ in }

    var body: some View {
        if hasContent(personal) || hasContent(work) {
            HStack(alignment: .top) {
                side(personal, alignment: .leading)
                side(work, alignment: .trailing)
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
    }

    private func side(_ entry: (profile: Profile, usage: ProfileUsage?)?, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 4) {
            if let entry {
                if let text = note(for: entry.usage) {
                    Text(text)
                        .multilineTextAlignment(alignment == .leading ? .leading : .trailing)
                }
                if entry.usage?.needsSignIn == true {
                    Button("Sign in \(entry.profile.name)…") { signIn(entry.profile) }
                        .controlSize(.small)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .top))
    }

    /// No usage entry yet means the first refresh hasn't finished.
    private func note(for usage: ProfileUsage?) -> String? {
        guard let usage else { return "Loading…" }
        return usage.note
    }

    private func hasContent(_ entry: (profile: Profile, usage: ProfileUsage?)?) -> Bool {
        guard let entry else { return false }
        return note(for: entry.usage) != nil || entry.usage?.needsSignIn == true
    }
}

#Preview("Notes and sign-in") {
    VStack(spacing: 16) {
        ProfileNotesRow(personal: (PreviewData.personal, PreviewData.signedIn), work: (PreviewData.work, PreviewData.notSignedIn))
        ProfileNotesRow(personal: (PreviewData.personal, PreviewData.rateLimited), work: (PreviewData.work, PreviewData.expired))
        ProfileNotesRow(personal: (PreviewData.personal, nil), work: (PreviewData.work, nil))
        ProfileNotesRow(personal: (PreviewData.personal, PreviewData.signedIn), work: nil)   // renders nothing
    }
    .padding()
    .frame(width: 300)
}
