//
//  QuarterView.swift
//  OpenCode Go
//
//  The last four quarters of rate limits and each window's latest peak.
//

import SwiftUI
import UIKit

struct QuarterView: View {
    let events: [RateLimitEvent]
    let marks: [UsagePeriod: [UsagePeakMark]]
    /// The dashboard's window order, which the peaks panel follows.
    let order: [UsagePeriod]

    @Environment(\.dismiss) private var dismiss
    /// True for two seconds after the whole sheet was copied.
    @State private var isCopied = false
    /// The quarter whose summary was just put on the clipboard.
    @State private var copiedQuarter: Date?

    private var periods: [UsagePeriod] {
        order.isEmpty ? UsagePeriod.allCases : order
    }

    // MARK: - Quarters

    private struct QuarterSummary: Identifiable {
        let date: Date
        let seconds: TimeInterval
        let count: Int

        var id: Date { date }
    }

    /// The last four quarters, newest first, from the stored log.
    private var quarters: [QuarterSummary] {
        let calendar = Calendar.current
        let now = Date()
        let current = calendar.dateInterval(of: .quarter, for: now)?.start ?? now

        return (0..<4).map { offset in
            let start = calendar.date(byAdding: .month, value: -3 * offset, to: current) ?? current
            let end = calendar.date(byAdding: .month, value: 3, to: start) ?? start
            var seconds: TimeInterval = 0
            var count = 0

            for event in events {
                let from = max(event.occurredAt, start)
                let to = min(event.endedAt ?? now, end)
                if to > from {
                    seconds += to.timeIntervalSince(from)
                }

                if event.occurredAt >= start, event.occurredAt < end {
                    count += 1
                }
            }

            return QuarterSummary(date: start, seconds: seconds, count: count)
        }
    }

    private var hasHistory: Bool {
        quarters.contains { $0.count > 0 || $0.seconds >= 1 } || marks.values.contains { !$0.isEmpty }
    }

    /// The quarter with the most rate-limited time, if any quarter has any.
    private var busiestQuarter: QuarterSummary? {
        quarters.filter { $0.seconds >= 1 }.max { $0.seconds < $1.seconds }
    }

    private var busiestText: String? {
        guard let busiestQuarter else { return nil }
        let name = quarterLabel(for: busiestQuarter.date)
        let duration = RateLimitDuration.total(busiestQuarter.seconds)
        return "busiest · \(name) · \(duration) limited"
    }

    /// The quiet line, shown when no quarter has any limited time at all.
    private var quietText: String? {
        let calendar = Calendar.current
        let now = Date()
        let current = calendar.dateInterval(of: .quarter, for: now)?.start ?? now
        guard let start = calendar.date(byAdding: .month, value: -9, to: current) else { return nil }

        let hasLimits = events.contains { event in
            (event.endedAt ?? now) >= start
        }
        guard !hasLimits else { return nil }
        guard let oldest = events.map({ $0.occurredAt }).min() else { return nil }

        return "all quiet · no limits since \(QuarterView.quietFormatter.string(from: oldest))"
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: 12) {
                        quartersPanel

                        if let busiestText {
                            Text(busiestText)
                                .font(.mono(11))
                                .foregroundStyle(Theme.muted)
                                .padding(.leading, 4)
                        }

                        peaksPanel

                        if let quietText {
                            Text(quietText)
                                .font(.mono(11))
                                .foregroundStyle(Theme.muted)
                                .padding(.leading, 4)
                        }

                        if !hasHistory {
                            Text("no history yet")
                                .font(.mono(11))
                                .foregroundStyle(Theme.muted)
                                .padding(.leading, 4)
                        }

                        noteRow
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
                + Text(" quarter").foregroundStyle(Theme.text)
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

    private var quartersPanel: some View {
        panel("QUARTERS") {
            VStack(spacing: 0) {
                ForEach(Array(quarters.enumerated()), id: \.element.id) { index, quarter in
                    if index > 0 {
                        separator
                    }

                    quarterRow(quarter)
                }
            }
        }
    }

    private func quarterRow(_ quarter: QuarterSummary) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(quarterLabel(for: quarter.date))
                        .font(.mono(15, .semibold))
                        .foregroundStyle(Theme.text)

                    Text(quarterDetailText(quarter))
                        .font(.mono(12))
                        .foregroundStyle(Theme.muted)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 4) {
                    Text(quarterTimeText(quarter))
                        .font(.mono(13))
                        .foregroundStyle(Theme.muted)

                    Button {
                        copy(quarter)
                    } label: {
                        Group {
                            if copiedQuarter == quarter.date {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .semibold))
                            } else {
                                Image(systemName: "doc.on.doc")
                                    .font(.system(size: 12, weight: .regular))
                            }
                        }
                        .foregroundStyle(Theme.muted)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("copy this quarter")
                }
            }

            if copiedQuarter == quarter.date {
                Text("copied")
                    .font(.mono(11))
                    .foregroundStyle(Theme.muted)
                    .padding(.leading, 4)
            }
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
        let mark = marks[period]?.first

        return HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(period.title)
                    .font(.mono(15, .semibold))
                    .foregroundStyle(Theme.text)

                if let mark {
                    Text("\(mark.percent)% · \(mark.reachedText)")
                        .font(.mono(12))
                        .foregroundStyle(Theme.muted)
                } else {
                    Text("no peaks yet")
                        .font(.mono(12))
                        .foregroundStyle(Theme.muted)
                }
            }

            Spacer(minLength: 8)

            if let mark {
                Text("\(mark.percent)%")
                    .font(.mono(15, .semibold))
                    .foregroundStyle(
                        UsageTint.color(percent: Double(mark.percent), isRateLimited: false)
                    )
            } else {
                Text("—")
                    .font(.mono(15, .semibold))
                    .foregroundStyle(Theme.muted)
            }
        }
        .padding(.vertical, 9)
    }

    // MARK: - Notes

    private var noteRow: some View {
        HStack(alignment: .top, spacing: 8) {
            HStack(spacing: 7) {
                Circle()
                    .fill(Theme.green)
                    .frame(width: 6, height: 6)

                Text("from the stored log · last four quarters")
                    .font(.mono(11))
                    .foregroundStyle(Theme.muted)
            }

            Spacer(minLength: 8)

            actions
        }
        .padding(.horizontal, 4)
    }

    /// The sheet-wide copy and share actions, offered while it has history.
    @ViewBuilder
    private var actions: some View {
        if hasHistory {
            HStack(spacing: 18) {
                Button(action: copySummary) {
                    VStack(spacing: 3) {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 15, weight: .regular))

                        Text(isCopied ? "copied" : "copy")
                            .font(.mono(10))
                    }
                    .foregroundStyle(Theme.muted)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                ShareLink(item: summaryText) {
                    VStack(spacing: 3) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 15, weight: .regular))

                        Text("share")
                            .font(.mono(10))
                    }
                    .foregroundStyle(Theme.muted)
                    .contentShape(Rectangle())
                }
            }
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

    private static let quietFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = "d MMM yyyy"
        return formatter
    }()

    private func quarterLabel(for date: Date) -> String {
        let calendar = Calendar.current
        let quarter = calendar.component(.quarter, from: date)
        let year = calendar.component(.year, from: date)
        return "Q\(quarter) \(year)"
    }

    private func quarterDetailText(_ quarter: QuarterSummary) -> String {
        guard quarter.count > 0 || quarter.seconds >= 1 else { return "no limits" }

        let limits = quarter.count == 1 ? "1 limit" : "\(quarter.count) limits"
        return "\(RateLimitDuration.total(quarter.seconds)) limited · \(limits)"
    }

    /// The quarter's limited time on the right, as the sheet's rows show it.
    private func quarterTimeText(_ quarter: QuarterSummary) -> String {
        guard quarter.count > 0 || quarter.seconds >= 1 else { return "—" }
        return RateLimitDuration.total(quarter.seconds)
    }

    // MARK: - Copy

    /// The sheet's contents, one line per quarter and then one per window's peak.
    private var summaryText: String {
        var lines = quarters.map { quarter in
            "\(quarterLabel(for: quarter.date)) · \(quarterDetailText(quarter))"
        }

        for period in periods {
            if let mark = marks[period]?.first {
                lines.append("\(period.title) · \(mark.percent)% · \(mark.reachedText)")
            } else {
                lines.append("\(period.title) · no peaks yet")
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

    /// One quarter as the clipboard sees it: "Q4 2025 · 18h 40m limited · 41 limits".
    private func quarterSummaryText(_ quarter: QuarterSummary) -> String {
        "\(quarterLabel(for: quarter.date)) · \(quarterDetailText(quarter))"
    }

    /// Puts one quarter on the clipboard, with a muted "copied" under its row.
    private func copy(_ quarter: QuarterSummary) {
        UIPasteboard.general.string = quarterSummaryText(quarter)
        copiedQuarter = quarter.date

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            if copiedQuarter == quarter.date {
                copiedQuarter = nil
            }
        }
    }
}
