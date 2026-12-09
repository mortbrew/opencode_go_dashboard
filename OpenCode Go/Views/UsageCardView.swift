//
//  UsageCardView.swift
//  OpenCode Go
//
//  One limit window: ring gauge, name, status badge, live reset countdown and
//  the projected pace towards the reset.
//

import SwiftUI

struct UsageCardView: View {
    let period: UsagePeriod
    let limit: UsageLimit
    let peak: UsagePeak?
    let onSelect: () -> Void

    private var tint: Color {
        UsageTint.color(percent: limit.clampedPercent, isRateLimited: limit.isRateLimited)
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            row(now: context.date)
        }
        .padding(14)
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
        let pace = UsagePace.make(period: period, limit: limit, now: now)
        let isSoon = limit.isResettingSoon(from: now) && !limit.isRateLimited

        return HStack(alignment: .center, spacing: 16) {
            UsageRingView(
                percent: limit.clampedPercent,
                tint: tint,
                accessibilityText: "\(period.title), \(limit.roundedPercent) percent used, \(limit.statusLabel)",
                projectedPercent: pace.projectedPercent,
                peakPercent: peak?.percent
            )

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(period.title)
                        .font(.mono(14, .semibold))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Spacer(minLength: 0)

                    StatusBadge(label: limit.statusLabel, tint: limit.isRateLimited ? Theme.red : Theme.green)

                    if isSoon {
                        soonTag
                    }
                }

                Text(period.detail)
                    .font(.mono(10))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(limit.countdown(from: now))
                        .font(.mono(12))
                        .foregroundStyle(limit.isResettingSoon(from: now) ? Theme.amber : Theme.text)

                    Text(pace.text)
                        .font(.mono(10))
                        .foregroundStyle(pace.exhaustsBeforeReset ? Theme.amber : Theme.muted)

                    Text(limit.resetStamp(useUTC: AppSettings.shared.usesUTC))
                        .font(.mono(10))
                        .foregroundStyle(Theme.muted)

                    if let peak {
                        Text("peak \(peak.percent)%")
                            .font(.mono(10))
                            .foregroundStyle(Theme.muted)
                    }
                }
                .padding(.top, 2)
            }
        }
    }

    /// The amber "soon" tag shown while the reset is under 15 minutes away.
    private var soonTag: some View {
        Text("soon")
            .font(.mono(9, .semibold))
            .tracking(0.6)
            .foregroundStyle(Theme.amber)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(Theme.amber.opacity(0.12), in: RoundedRectangle(cornerRadius: 4))
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .stroke(Theme.amber.opacity(0.35), lineWidth: 0.5)
            )
    }
}
