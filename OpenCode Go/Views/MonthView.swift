//
//  MonthView.swift
//  OpenCode Go
//
//  The last thirty days of rate limits and each window's latest peak.
//

import SwiftUI
import UIKit

struct MonthView: View {
    let events: [RateLimitEvent]
    let marks: [UsagePeriod: [UsagePeakMark]]
    /// The dashboard's window order, which the peaks panel follows.
    let order: [UsagePeriod]

    @Environment(\.dismiss) private var dismiss
    @State private var isCopied = false
    /// The day whose summary was just put on the clipboard.
    @State private var copiedDay: Date?
    /// The window whose limits the sheet shows; nil is every window.
    @State private var focus: UsagePeriod?

    private var periods: [UsagePeriod] {
        order.isEmpty ? UsagePeriod.allCases : order
    }

    /// The windows the peaks panel shows, following the picker.
    private var focusedPeriods: [UsagePeriod] {
        guard let focus else { return periods }
        return [focus]
    }

    /// The entries the chosen window contributes, or every entry for all windows.
    private var focusedEvents: [RateLimitEvent] {
        guard let focus else { return events }
        return events.filter { $0.period == focus }
    }

    // MARK: - Days

    private struct DaySummary: Identifiable {
        let date: Date
        let seconds: TimeInterval
        let count: Int
        let lastTime: Date?

        var id: Date { date }
    }

    /// The last thirty days, newest first, from the stored log.
    private var days: [DaySummary] {
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)

        var summaries: [DaySummary] = []

        for offset in 0..<30 {
            guard let start = calendar.date(byAdding: .day, value: -offset, to: today),
                  let end = calendar.date(byAdding: .day, value: 1, to: start) else { continue }

            var seconds: TimeInterval = 0
            var count = 0
            var lastTime: Date?

            for event in focusedEvents {
                let from = max(event.occurredAt, start)
                let to = min(event.endedAt ?? now, end)
                if to > from {
                    seconds += to.timeIntervalSince(from)
                }

                if event.occurredAt >= start, event.occurredAt < end {
                    count += 1
                    if lastTime.map({ event.occurredAt > $0 }) ?? true {
                        lastTime = event.occurredAt
                    }
                }
            }

            summaries.append(DaySummary(date: start, seconds: seconds, count: count, lastTime: lastTime))
        }

        return summaries
    }

    private var hasHistory: Bool {
        days.contains { $0.count > 0 || $0.seconds >= 1 } || marks.values.contains { !$0.isEmpty }
    }

    /// The day with the most rate-limited time, if any day has any.
    private var busiestDay: DaySummary? {
        days.filter { $0.seconds >= 1 }.max { $0.seconds < $1.seconds }
    }

    private var busiestText: String? {
        guard let busiestDay else { return nil }
        let duration = RateLimitDuration.total(busiestDay.seconds)
        return "busiest · \(dayLabel(for: busiestDay.date)) · \(duration) limited"
    }

    /// The quiet line, shown when the whole period has no limited time at all.
    private var quietText: String? {
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)
        guard let start = calendar.date(byAdding: .day, value: -29, to: today) else { return nil }

        let hasLimits = events.contains { event in
            (event.endedAt ?? now) >= start
        }
        guard !hasLimits else { return nil }
        guard let oldest = events.map({ $0.occurredAt }).min() else { return nil }

        return "all quiet · no limits since \(MonthView.quietFormatter.string(from: oldest))"
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: 12) {
                        daysPanel

                        windowPicker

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
                + Text(" month").foregroundStyle(Theme.text)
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
        panel("DAYS") {
            VStack(spacing: 0) {
                ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                    if index > 0 {
                        separator
                    }

                    dayRow(day)
                }
            }
        }
    }

    private func dayRow(_ day: DaySummary) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(dayLabel(for: day.date))
                        .font(.mono(15, .semibold))
                        .foregroundStyle(Theme.text)

                    Text(dayDetailText(day))
                        .font(.mono(12))
                        .foregroundStyle(Theme.muted)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 2) {
                    Text(dayTimeText(day))
                        .font(.mono(13))
                        .foregroundStyle(Theme.muted)

                    Button {
                        copy(day)
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                            .frame(width: 22, height: 22)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("copy this day")
                }
            }

            if copiedDay == day.date {
                Text("copied")
                    .font(.mono(11))
                    .foregroundStyle(Theme.muted)
                    .padding(.leading, 4)
            }
        }
        .padding(.vertical, 9)
    }

    private var windowPicker: some View {
        HStack(spacing: 6) {
            choice("all windows", period: nil)

            ForEach(periods) { period in
                choice(period.shortTitle, period: period)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 4)
    }

    private func choice(_ title: String, period: UsagePeriod?) -> some View {
        let isSelected = focus == period

        return Button {
            focus = period
        } label: {
            Text(title)
                .font(.mono(11, .semibold))
                .foregroundStyle(isSelected ? Theme.text : Theme.muted)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    isSelected ? Color(hex: 0x1E1E1E) : Color.clear,
                    in: Capsule()
                )
                .overlay(
                    Capsule()
                        .stroke(isSelected ? Theme.hairline : Color.clear, lineWidth: 1)
                )
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var peaksPanel: some View {
        panel("PEAKS") {
            VStack(spacing: 0) {
                ForEach(Array(focusedPeriods.enumerated()), id: \.element) { index, period in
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

            Text("from the stored log · last thirty days")
                .font(.mono(11))
                .foregroundStyle(Theme.muted)

            Spacer(minLength: 0)
        }
        .padding(.leading, 4)
    }

    /// The copy action, only offered while the sheet has history.
    @ViewBuilder
    private var copyRow: some View {
        if hasHistory {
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
        }
    }

    /// The sheet's contents, one line per day and then one per window's peak.
    private var summaryText: String {
        var lines: [String] = []

        // A narrowed summary names the window above its first day; all windows stay unnamed.
        if let focus {
            lines.append("window: \(focus.shortTitle)")
        }

        lines.append(contentsOf: days.map { day in
            "\(dayLabel(for: day.date)) · \(dayDetailText(day))"
        })

        for period in focusedPeriods {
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

    private func dayLabel(for date: Date) -> String {
        let calendar = Calendar.current

        if calendar.isDateInToday(date) {
            return "today"
        }
        if calendar.isDateInYesterday(date) {
            return "yesterday"
        }
        return MonthView.dayFormatter.string(from: date)
    }

    private func dayDetailText(_ day: DaySummary) -> String {
        guard day.count > 0 || day.seconds >= 1 else { return "no limits" }

        let limits = day.count == 1 ? "1 limit" : "\(day.count) limits"
        return "\(RateLimitDuration.total(day.seconds)) limited · \(limits)"
    }

    private func dayTimeText(_ day: DaySummary) -> String {
        guard let lastTime = day.lastTime else { return "—" }
        return MonthView.timeFormatter.string(from: lastTime)
    }

    /// One day as the clipboard sees it: "yesterday · 1h 20m limited · 3 limits · last 21:40".
    private func daySummaryText(_ day: DaySummary) -> String {
        var text = "\(dayLabel(for: day.date)) · \(dayDetailText(day))"
        if let lastTime = day.lastTime {
            text += " · last \(MonthView.timeFormatter.string(from: lastTime))"
        }
        return text
    }

    /// Puts one day on the clipboard, with a muted "copied" under its row.
    private func copy(_ day: DaySummary) {
        UIPasteboard.general.string = daySummaryText(day)
        copiedDay = day.date

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            if copiedDay == day.date {
                copiedDay = nil
            }
        }
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = "EEE d MMM"
        return formatter
    }()

    private static let quietFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = "d MMM yyyy"
        return formatter
    }()
}
