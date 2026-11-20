import SwiftUI

/// One limit for the two shown accounts on a single track.
///
///     42%         SESSION          7%
///     ━━━━━━━━━━━━━━━━|━━
///     in 2 hr                  in 4 hr
///
/// The Personal account grows from the centre to the left, the Work account to the right.
/// A side that has no reading shows "–" and an empty half.
struct DivergingUsageBar: View {
    let label: String
    let personal: UsageWindow?
    let work: UsageWindow?

    private let barHeight: CGFloat = 6

    var body: some View {
        VStack(spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                percentage(personal, tint: ProfileKind.personal.tint)
                Spacer()
                Text(label.uppercased())
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                percentage(work, tint: ProfileKind.work.tint)
            }

            track
                .frame(height: barHeight)
                .animation(.easeOut(duration: 0.3), value: [personal?.fraction, work?.fraction])

            HStack {
                resetTime(personal)
                Spacer()
                resetTime(work)
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
            .padding(.top, 3)   // clears the centre mark, which pokes 3pt below the track
        }
    }

    private var track: some View {
        GeometryReader { geometry in
            let half = geometry.size.width / 2
            let leftWidth = half * (personal?.fraction ?? 0)
            let rightWidth = half * (work?.fraction ?? 0)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.quaternary)

                UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 3)
                    .fill(ProfileKind.personal.tint)
                    .frame(width: leftWidth)
                    .offset(x: half - leftWidth)

                UnevenRoundedRectangle(bottomTrailingRadius: 3, topTrailingRadius: 3)
                    .fill(ProfileKind.work.tint)
                    .frame(width: rightWidth)
                    .offset(x: half)

                Rectangle()   // centre mark
                    .fill(.secondary)
                    .frame(width: 1, height: geometry.size.height + 6)
                    .offset(x: half - 0.5)
            }
        }
    }

    @ViewBuilder
    private func percentage(_ window: UsageWindow?, tint: Color) -> some View {
        if let window {
            Text(window.percentText)
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(window.isNearLimit ? .red : tint)
        } else {
            Text("–")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
    }

    @ViewBuilder
    private func resetTime(_ window: UsageWindow?) -> some View {
        if let reset = window?.resetsAt {
            Text(reset.formatted(.relative(presentation: .named)))
        } else {
            Text(" ")   // keeps the row height stable
        }
    }
}

#Preview("Typical") {
    VStack(spacing: 12) {
        DivergingUsageBar(label: "Session", personal: PreviewData.window(42, hours: 2), work: PreviewData.window(7, hours: 4))
        DivergingUsageBar(label: "Week", personal: PreviewData.window(18, hours: 72), work: PreviewData.window(81, hours: 120))
    }
    .padding()
    .frame(width: 300)
}

#Preview("Edge cases") {
    VStack(spacing: 12) {
        DivergingUsageBar(label: "Near limit", personal: PreviewData.window(96, hours: 1), work: PreviewData.window(100, hours: 3))
        DivergingUsageBar(label: "Empty", personal: PreviewData.window(0, hours: 5), work: PreviewData.window(0, hours: 5))
        DivergingUsageBar(label: "Work missing", personal: PreviewData.window(55, hours: 2), work: nil)
        DivergingUsageBar(label: "No data", personal: nil, work: nil)
    }
    .padding()
    .frame(width: 300)
}
