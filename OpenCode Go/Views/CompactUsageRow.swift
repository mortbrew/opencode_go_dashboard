//
//  CompactUsageRow.swift
//  OpenCode Go
//
//  One window as a single line: name, percent and countdown.
//

import SwiftUI

struct CompactUsageRow: View {
    let period: UsagePeriod
    let limit: UsageLimit
    /// How many limits this window had in the last 24 hours.
    let limitCount: Int
    let onSelect: () -> Void

    private var tint: Color {
        UsageTint.color(percent: limit.clampedPercent, isRateLimited: limit.isRateLimited)
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            row(now: context.date)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Theme.hairline, lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .onTapGesture { onSelect() }
        .accessibilityAddTraits(.isButton)
    }

    private func row(now: Date) -> some View {
        HStack(spacing: 10) {
            Text(period.title)
                .font(.mono(13, .semibold))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Spacer(minLength: 8)

            Text("\(limit.roundedPercent)%")
                .font(.mono(13, .semibold))
                .foregroundStyle(tint)

            Text(limit.relativeCountdown(from: now))
                .font(.mono(11))
                .foregroundStyle(limit.isResettingSoon(from: now) ? Theme.amber : Theme.muted)

            Text("· \(limitCount)")
                .font(.mono(11))
                .foregroundStyle(Theme.muted)
        }
    }
}
