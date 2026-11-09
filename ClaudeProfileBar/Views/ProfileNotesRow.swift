import SwiftUI

/// Sign-in or error notes, each under its own profile's side of the bars.
/// Shows a "Sign in…" button on a side whose Claude Code sign-in is missing or expired.
/// Renders nothing when both sides are fine.
struct ProfileNotesRow: View {
    let personal: ProfileUsage?
    let work: ProfileUsage?
    var signIn: (Profile) -> Void = { _ in }

    var body: some View {
        if hasContent(personal) || hasContent(work) {
            HStack(alignment: .top) {
                side(.personal, usage: personal, alignment: .leading)
                side(.work, usage: work, alignment: .trailing)
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
    }

    private func side(_ profile: Profile, usage: ProfileUsage?, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 4) {
            if let text = note(for: usage) {
                Text(text)
                    .multilineTextAlignment(alignment == .leading ? .leading : .trailing)
            }
            if usage?.needsSignIn == true {
                Button("Sign in \(profile.title)…") { signIn(profile) }
                    .controlSize(.small)
            }
        }
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .top))
    }

    /// No usage entry yet means the first refresh hasn't finished.
    private func note(for usage: ProfileUsage?) -> String? {
        guard let usage else { return "Loading…" }
        return usage.note
    }

    private func hasContent(_ usage: ProfileUsage?) -> Bool {
        note(for: usage) != nil || usage?.needsSignIn == true
    }
}

#Preview("Notes and sign-in") {
    VStack(spacing: 16) {
        ProfileNotesRow(personal: PreviewData.signedIn, work: PreviewData.notSignedIn)
        ProfileNotesRow(personal: PreviewData.rateLimited, work: PreviewData.expired)
        ProfileNotesRow(personal: nil, work: nil)
        ProfileNotesRow(personal: PreviewData.signedIn, work: PreviewData.signedIn)   // renders nothing
    }
    .padding()
    .frame(width: 300)
}
