//
//  TodayView.swift
//  OpenCode Go
//
//  The last 24 hours and each window's figure in one place.
//

import SwiftUI
import UIKit

struct TodayView: View {
    let windows: UsageWindows
    let lastUpdated: Date?
    let events: [RateLimitEvent]
    let marks: [UsagePeriod: [UsagePeakMark]]
    /// The dashboard's window order, which these rows follow.
    let order: [UsagePeriod]

    @Environment(\.dismiss) private var dismiss
    @State private var isCopied = false

    private var periods: [UsagePeriod] {
        order.isEmpty ? UsagePeriod.allCases : order
    }

    /// The window-time spent rate-limited and the number of limits in 24 hours.
    private var totals: (seconds: TimeInterval, count: Int) {
        let now = Date()
        let dayAgo = now.addingTimeInterval(-86_400)
        var seconds: TimeInterval = 0
        var count = 0

        for event in events where event.occurredAt >= dayAgo {
            count += 1

            let start = max(event.occurredAt, dayAgo)
            let end = min(event.endedAt ?? now, now)
            seconds += max(end.timeIntervalSince(start), 0)
        }

        return (seconds, count)
    }

    private var limitedText: String {
        totals.seconds >= 1 ? RateLimitDuration.total(totals.seconds) : "none"
    }

    private var updatedText: String {
        guard let lastUpdated else { return "no update yet" }
        return lastUpdated.formatted(date: .omitted, time: .standard)
    }

    /// The window's newest mark reached today, if there is one.
    private func todayPeak(for period: UsagePeriod) -> UsagePeakMark? {
        (marks[period] ?? []).first { Calendar.current.isDateInToday($0.reachedAt) }
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: 12) {
                        totalsPanel
                        windowsPanel
                        allowanceNote
                        copyRow
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 28)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            (
                Text(">").foregroundStyle(Theme.green)
                + Text(" today").foregroundStyle(Theme.text)
            )
            .font(.mono(20, .semibold))

            Spacer(minLength: 8)

            Button {
                dismiss()
            } label: {
                Text("done")
                    .font(.mono(13, .semibold))
                    .foregroundStyle(Theme.text.opacity(0.85))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .background(Color(hex: 0x1E1E1E), in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 16)
    }

    // MARK: - Panels

    private var totalsPanel: some View {
        panel("TOTALS") {
            VStack(spacing: 0) {
                factRow("limited", value: limitedText)
                separator
                factRow("limits", value: "\(totals.count)")
                separator
                factRow("updated", value: updatedText)
            }

            Text("in the last 24 hours")
                .font(.mono(11))
                .foregroundStyle(Theme.muted)
                .padding(.top, 2)
        }
    }

    private var windowsPanel: some View {
        panel("WINDOWS") {
            VStack(spacing: 0) {
                ForEach(Array(periods.enumerated()), id: \.element) { index, period in
                    if index > 0 {
                        separator
                    }

                    windowRow(for: period)
                }
            }
        }
    }

    private func windowRow(for period: UsagePeriod) -> some View {
        let limit = windows[period]
        let peak = todayPeak(for: period)

        return HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(period.title)
                    .font(.mono(15, .semibold))
                    .foregroundStyle(Theme.text)

                if let peak {
                    Text("peak \(peak.percent)% · \(peak.reachedText)")
                        .font(.mono(12))
                        .foregroundStyle(Theme.muted)
                } else {
                    Text("no peak today")
                        .font(.mono(12))
                        .foregroundStyle(Theme.muted)
                }
            }

            Spacer(minLength: 8)

            Text("\(limit.roundedPercent)%")
                .font(.mono(15, .semibold))
                .foregroundStyle(
                    UsageTint.color(percent: limit.clampedPercent, isRateLimited: limit.isRateLimited)
                )
        }
        .padding(.vertical, 9)
    }

    // MARK: - Building blocks

    private func panel<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.mono(11, .medium))
                .tracking(0.8)
                .foregroundStyle(Theme.muted)
                .padding(.bottom, 6)

            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Theme.hairline, lineWidth: 1)
        )
    }

    private func factRow(_ title: String, value: String) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.mono(14))
                .foregroundStyle(Theme.text)

            Spacer(minLength: 8)

            Text(value)
                .font(.mono(14))
                .foregroundStyle(Theme.text)
        }
        .padding(.vertical, 9)
    }

    private var separator: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(height: 1)
    }

    /// The sheet's contents, as the clipboard and the share sheet see them.
    private var summaryText: String {
        var lines = [
            "limited: \(limitedText)",
            "limits: \(totals.count)",
            "updated: \(updatedText)"
        ]

        for period in periods {
            let limit = windows[period]

            if let peak = todayPeak(for: period) {
                lines.append("\(period.title): \(limit.roundedPercent)% · peak \(peak.percent)% · \(peak.reachedText)")
            } else {
                lines.append("\(period.title): \(limit.roundedPercent)% · no peak today")
            }
        }

        return lines.joined(separator: "\n")
    }

    private var copyRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Button(action: copySummary) {
                    HStack(spacing: 8) {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 11, weight: .semibold))

                        Text("copy")
                            .font(.mono(12, .semibold))

                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Theme.hairline, lineWidth: 1)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                ShareLink(item: summaryText) {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 11, weight: .semibold))

                        Text("share")
                            .font(.mono(12, .semibold))
                    }
                    .foregroundStyle(Theme.muted)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Theme.hairline, lineWidth: 1)
                    )
                    .contentShape(Rectangle())
                }
            }

            if isCopied {
                Text("copied")
                    .font(.mono(11))
                    .foregroundStyle(Theme.muted)
                    .padding(.leading, 4)
            }
        }
        .padding(.top, 2)
    }

    private func copySummary() {
        UIPasteboard.general.string = summaryText
        isCopied = true

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            isCopied = false
        }
    }

    private var allowanceNote: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(Theme.green)
                .frame(width: 6, height: 6)

            Text("shared monthly allowance")
                .font(.mono(11))
                .foregroundStyle(Theme.muted)

            Spacer(minLength: 0)
        }
        .padding(.leading, 4)
    }
}
