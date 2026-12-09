//
//  YearView.swift
//  OpenCode Go
//
//  The last twelve months of rate limits and each window's latest peak.
//

import SwiftUI
import UIKit

struct YearView: View {
    let events: [RateLimitEvent]
    let marks: [UsagePeriod: [UsagePeakMark]]
    /// The dashboard's window order, which the peaks panel follows.
    let order: [UsagePeriod]

    @Environment(\.dismiss) private var dismiss
    @State private var isCopied = false
    /// True for two seconds after every month was copied in one go.
    @State private var isAllCopied = false
    /// The month whose summary was just put on the clipboard.
    @State private var copiedMonth: Date?

    private var periods: [UsagePeriod] {
        order.isEmpty ? UsagePeriod.allCases : order
    }

    // MARK: - Months

    private struct MonthSummary: Identifiable {
        let date: Date
        let seconds: TimeInterval
        let count: Int

        var id: Date { date }
    }

    /// The last twelve months, newest first, from the stored log.
    private var months: [MonthSummary] {
        let calendar = Calendar.current
        let now = Date()
        let currentMonth = calendar.dateInterval(of: .month, for: now)?.start ?? now

        return (0..<12).map { offset in
            let start = calendar.date(byAdding: .month, value: -offset, to: currentMonth) ?? currentMonth
            let end = calendar.date(byAdding: .month, value: 1, to: start) ?? start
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

            return MonthSummary(date: start, seconds: seconds, count: count)
        }
    }

    private var hasHistory: Bool {
        months.contains { $0.count > 0 || $0.seconds >= 1 } || marks.values.contains { !$0.isEmpty }
    }

    /// The month with the most rate-limited time, if any month has any.
    private var busiestMonth: MonthSummary? {
        months.filter { $0.seconds >= 1 }.max { $0.seconds < $1.seconds }
    }

    private var busiestText: String? {
        guard let busiestMonth else { return nil }
        let name = YearView.monthFormatter.string(from: busiestMonth.date)
        let duration = RateLimitDuration.total(busiestMonth.seconds)
        return "busiest · \(name) · \(duration) limited"
    }

    /// The quiet line, shown when the whole period has no limited time at all.
    private var quietText: String? {
        let calendar = Calendar.current
        let now = Date()
        let currentMonth = calendar.dateInterval(of: .month, for: now)?.start ?? now
        guard let start = calendar.date(byAdding: .month, value: -11, to: currentMonth) else { return nil }

        let hasLimits = events.contains { event in
            (event.endedAt ?? now) >= start
        }
        guard !hasLimits else { return nil }
        guard let oldest = events.map({ $0.occurredAt }).min() else { return nil }

        return "all quiet · no limits since \(YearView.quietFormatter.string(from: oldest))"
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: 12) {
                        monthsPanel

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

                        note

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
                + Text(" year").foregroundStyle(Theme.text)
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

    private var monthsPanel: some View {
        panel("MONTHS") {
            VStack(spacing: 0) {
                ForEach(Array(months.enumerated()), id: \.element.id) { index, month in
                    if index > 0 {
                        separator
                    }

                    monthRow(month)
                }
            }
        }
    }

    private func monthRow(_ month: MonthSummary) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(YearView.monthFormatter.string(from: month.date))
                        .font(.mono(15, .semibold))
                        .foregroundStyle(Theme.text)

                    Text(monthDetailText(month))
                        .font(.mono(12))
                        .foregroundStyle(Theme.muted)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 2) {
                    Text(monthTimeText(month))
                        .font(.mono(13))
                        .foregroundStyle(Theme.muted)

                    Button {
                        copy(month)
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                            .frame(width: 22, height: 22)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("copy this month")
                }
            }

            if copiedMonth == month.date {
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

    private var note: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(Theme.green)
                .frame(width: 6, height: 6)

            Text("from the stored log · last twelve months")
                .font(.mono(11))
                .foregroundStyle(Theme.muted)

            Spacer(minLength: 0)
        }
        .padding(.leading, 4)
    }

    /// The copy and share actions, only offered while the sheet has history.
    @ViewBuilder
    private var copyRow: some View {
        if hasHistory {
            HStack(spacing: 8) {
                Button(action: copySummary) {
                    HStack(spacing: 6) {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 11, weight: .semibold))

                        Text(isCopied ? "copied" : "copy")
                            .font(.mono(11, .semibold))
                    }
                    .foregroundStyle(Theme.muted)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                ShareLink(item: summaryText) {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 11, weight: .semibold))

                        Text("share")
                            .font(.mono(11, .semibold))
                    }
                    .foregroundStyle(Theme.muted)
                    .contentShape(Rectangle())
                }

                Button(action: copyAllMonths) {
                    HStack(spacing: 6) {
                        Image(systemName: "rectangle.on.rectangle")
                            .font(.system(size: 11, weight: .semibold))

                        Text(isAllCopied ? "copied" : "copy all")
                            .font(.mono(11, .semibold))
                    }
                    .foregroundStyle(Theme.muted)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.leading, 4)
        }
    }

    /// The sheet's contents, one line per month and then one per window's peak.
    private var summaryText: String {
        var lines = months.map { month in
            "\(YearView.monthFormatter.string(from: month.date)) · \(monthDetailText(month))"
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

    /// Puts all twelve months and the three peaks on the clipboard at once.
    private func copyAllMonths() {
        UIPasteboard.general.string = summaryText
        isAllCopied = true

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            isAllCopied = false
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

    private func monthDetailText(_ month: MonthSummary) -> String {
        guard month.count > 0 || month.seconds >= 1 else { return "no limits" }

        let limits = month.count == 1 ? "1 limit" : "\(month.count) limits"
        return "\(RateLimitDuration.total(month.seconds)) limited · \(limits)"
    }

    /// The month's limited time on the right, as the sheet's other rows show it.
    private func monthTimeText(_ month: MonthSummary) -> String {
        guard month.count > 0 || month.seconds >= 1 else { return "—" }
        return RateLimitDuration.total(month.seconds)
    }

    /// One month as the clipboard sees it: "Nov 2025 · 6h 40m limited · 14 limits".
    private func monthSummaryText(_ month: MonthSummary) -> String {
        "\(YearView.monthFormatter.string(from: month.date)) · \(monthDetailText(month))"
    }

    /// Puts one month on the clipboard, with a muted "copied" under its row.
    private func copy(_ month: MonthSummary) {
        UIPasteboard.general.string = monthSummaryText(month)
        copiedMonth = month.date

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            if copiedMonth == month.date {
                copiedMonth = nil
            }
        }
    }

    private static let monthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = "MMM yyyy"
        return formatter
    }()

    private static let quietFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = "d MMM yyyy"
        return formatter
    }()
}
