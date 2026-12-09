//
//  CompareView.swift
//  OpenCode Go
//
//  The three windows side by side over the last seven days.
//

import SwiftUI
import UIKit

struct CompareView: View {
    let events: [RateLimitEvent]
    let marks: [UsagePeriod: [UsagePeakMark]]
    /// The dashboard's window order, which both panels follow.
    let order: [UsagePeriod]

    @Environment(\.dismiss) private var dismiss
    @State private var isCopied = false

    private var periods: [UsagePeriod] {
        order.isEmpty ? UsagePeriod.allCases : order
    }

    // MARK: - Windows

    private struct WindowSummary {
        let seconds: TimeInterval
        let count: Int
        let peak: UsagePeakMark?
    }

    private func summary(for period: UsagePeriod) -> WindowSummary {
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)
        let start = calendar.date(byAdding: .day, value: -6, to: today) ?? today

        var seconds: TimeInterval = 0
        var count = 0

        for event in events where event.period == period {
            let from = max(event.occurredAt, start)
            let to = min(event.endedAt ?? now, now)
            if to > from {
                seconds += to.timeIntervalSince(from)
            }

            if event.occurredAt >= start {
                count += 1
            }
        }

        return WindowSummary(seconds: seconds, count: count, peak: marks[period]?.first)
    }

    private var hasHistory: Bool {
        periods.contains { period in
            let window = summary(for: period)
            return window.count > 0 || window.seconds >= 1 || window.peak != nil
        }
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: 12) {
                        daysPanel
                        peaksPanel

                        if !hasHistory {
                            Text("no history yet")
                                .font(.mono(11))
                                .foregroundStyle(Theme.muted)
                                .padding(.leading, 4)
                        }

                        note
                        actions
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
                + Text(" compare").foregroundStyle(Theme.text)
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

    private var daysPanel: some View {
        panel("LAST SEVEN DAYS") {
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
        let window = summary(for: period)

        return HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(period.title)
                    .font(.mono(15, .semibold))
                    .foregroundStyle(Theme.text)

                Text(limitedText(for: window))
                    .font(.mono(12))
                    .foregroundStyle(Theme.muted)
            }

            Spacer(minLength: 8)

            Text(percentText(for: window.peak))
                .font(.mono(15, .semibold))
                .foregroundStyle(percentTint(for: window.peak))
        }
        .padding(.vertical, 9)
    }

    private var peaksPanel: some View {
        panel("PEAKS") {
            VStack(spacing: 0) {
                ForEach(Array(periods.enumerated()), id: \.element) { index, period in
                    if index > 0 {
                        separator
                    }

                    peakRow(for: period)
                }
            }
        }
    }

    private func peakRow(for period: UsagePeriod) -> some View {
        let mark = summary(for: period).peak

        return HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(period.title)
                    .font(.mono(15, .semibold))
                    .foregroundStyle(Theme.text)

                if let mark {
                    Text("peak \(mark.percent)% · \(mark.reachedText)")
                        .font(.mono(12))
                        .foregroundStyle(Theme.muted)
                } else {
                    Text("no peaks yet")
                        .font(.mono(12))
                        .foregroundStyle(Theme.muted)
                }
            }

            Spacer(minLength: 8)

            Text(percentText(for: mark))
                .font(.mono(15, .semibold))
                .foregroundStyle(percentTint(for: mark))
        }
        .padding(.vertical, 9)
    }

    // MARK: - Notes

    private var note: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(Theme.green)
                .frame(width: 6, height: 6)

            Text("from the stored log · last seven days")
                .font(.mono(11))
                .foregroundStyle(Theme.muted)

            Spacer(minLength: 0)
        }
        .padding(.leading, 4)
    }

    /// The copy and share actions, offered while the sheet has history.
    @ViewBuilder
    private var actions: some View {
        if hasHistory {
            HStack(spacing: 8) {
                Button(action: copySummary) {
                    HStack(spacing: 8) {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 14, weight: .regular))

                        Text(isCopied ? "copied" : "copy")
                            .font(.mono(13, .semibold))
                    }
                    .foregroundStyle(Theme.text.opacity(0.85))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(Theme.background, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Theme.hairline, lineWidth: 1)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                ShareLink(item: summaryText) {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 14, weight: .regular))

                        Text("share")
                            .font(.mono(13, .semibold))
                    }
                    .foregroundStyle(Theme.text.opacity(0.85))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(Theme.background, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Theme.hairline, lineWidth: 1)
                    )
                    .contentShape(Rectangle())
                }
            }
            .padding(.top, 2)
        }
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

    private var separator: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(height: 1)
    }

    // MARK: - Values

    private func limitedText(for window: WindowSummary) -> String {
        guard window.count > 0 || window.seconds >= 1 else { return "no limits" }

        let limits = window.count == 1 ? "1 limit" : "\(window.count) limits"
        return "\(RateLimitDuration.total(window.seconds)) limited · \(limits)"
    }

    private func percentText(for mark: UsagePeakMark?) -> String {
        guard let mark else { return "—" }
        return "\(mark.percent)%"
    }

    private func percentTint(for mark: UsagePeakMark?) -> Color {
        guard let mark else { return Theme.muted }
        return UsageTint.color(percent: Double(mark.percent), isRateLimited: false)
    }

    // MARK: - Copy

    /// The sheet's contents, one line per window for each panel.
    private var summaryText: String {
        var lines: [String] = []

        for period in periods {
            let window = summary(for: period)
            lines.append("\(period.title): \(limitedText(for: window))")
        }

        for period in periods {
            let mark = summary(for: period).peak
            if let mark {
                lines.append("\(period.title) peak: \(mark.percent)% · \(mark.reachedText)")
            } else {
                lines.append("\(period.title) peak: no peaks yet")
            }
        }

        return lines.joined(separator: "\n")
    }

    private func copySummary() {
        UIPasteboard.general.string = summaryText
        isCopied = true

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            isCopied = false
        }
    }
}
