//
//  WeekdayTimeView.swift
//  OpenCode Go
//
//  How long each weekday was limited over the last four weeks.
//

import SwiftUI
import UIKit

struct WeekdayTimeView: View {
    let events: [RateLimitEvent]
    let lastUpdated: Date?

    @Environment(\.dismiss) private var dismiss
    @State private var isCopied = false
    /// The weekday whose bar was tapped, if any.
    @State private var selectedWeekday: WeekdayChoice?
    /// The window whose limits the bars count; nil is every window.
    @State private var focus: UsagePeriod?

    /// A weekday opened from its bar.
    private struct WeekdayChoice: Identifiable {
        /// Calendar's weekday number.
        let id: Int
    }

    private static let chartHeight: CGFloat = 84
    /// The days the bars cover.
    private static let periodDays = 28

    /// Monday through Sunday, as Calendar counts them (1 is Sunday).
    private static let weekOrder = [2, 3, 4, 5, 6, 7, 1]

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        return formatter
    }()

    /// One weekday and the time it spent limited across the four weeks.
    private struct WeekdayTotal: Identifiable {
        /// Calendar's weekday number, so the columns keep their places.
        let id: Int
        let title: String
        let seconds: TimeInterval

        var initial: String {
            String(title.prefix(1))
        }
    }

    // MARK: - Weekdays

    /// The entries the chosen window contributes, or every entry for all windows.
    private var focusedEvents: [RateLimitEvent] {
        guard let focus else { return events }
        return events.filter { $0.period == focus }
    }

    /// The last twenty-eight days, newest week first, Monday in the first column.
    private var days: [(date: Date, seconds: TimeInterval)] {
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)

        // Monday of the week that holds today.
        let weekday = calendar.component(.weekday, from: today)
        let daysSinceMonday = (weekday + 5) % 7
        guard let monday = calendar.date(byAdding: .day, value: -daysSinceMonday, to: today) else {
            return []
        }

        var result: [(date: Date, seconds: TimeInterval)] = []

        for week in 0..<4 {
            for day in 0..<7 {
                let offset = -(week * 7) + day
                guard let date = calendar.date(byAdding: .day, value: offset, to: monday) else { continue }
                result.append((date, seconds(on: date, calendar: calendar, now: now)))
            }
        }

        return result
    }

    private var hasHistory: Bool {
        !focusedEvents.isEmpty
    }

    /// How long the windows were limited on one day.
    private func seconds(on day: Date, calendar: Calendar, now: Date) -> TimeInterval {
        guard let end = calendar.date(byAdding: .day, value: 1, to: day) else { return 0 }

        var total: TimeInterval = 0
        for event in focusedEvents {
            let from = max(event.occurredAt, day)
            let to = min(event.endedAt ?? now, end)

            guard to > from else { continue }
            total += to.timeIntervalSince(from)
        }

        return total
    }

    /// The limited time of each weekday, Monday first.
    private var totals: [WeekdayTotal] {
        let calendar = Calendar.current

        var sums: [Int: TimeInterval] = [:]
        for day in days {
            let weekday = calendar.component(.weekday, from: day.date)
            sums[weekday, default: 0] += day.seconds
        }

        return WeekdayTimeView.weekOrder.map { weekday in
            WeekdayTotal(
                id: weekday,
                title: WeekdayTimeView.dayFormatter.weekdaySymbols[weekday - 1],
                seconds: sums[weekday] ?? 0
            )
        }
    }

    private var limitedSeconds: TimeInterval {
        totals.reduce(0) { $0 + $1.seconds }
    }

    /// The weekday with the most limited time, keeping Monday first when two tie.
    private var busiest: WeekdayTotal? {
        var best: WeekdayTotal?

        for total in totals where total.seconds >= 1 {
            if let current = best {
                if total.seconds > current.seconds {
                    best = total
                }
            } else {
                best = total
            }
        }

        return best
    }

    private var busiestText: String? {
        guard let busiest else { return nil }
        return "busiest · \(busiest.title) · \(RateLimitDuration.total(busiest.seconds)) limited"
    }

    /// True for the weekday with the most limited time, and never for a quiet one.
    private func isBusiest(_ total: WeekdayTotal) -> Bool {
        guard let busiest, busiest.seconds >= 1 else { return false }
        return total.id == busiest.id
    }

    /// The weekdays the windows never limited, hidden when every one of them did.
    private var quietWeekdaysText: String? {
        let quiet = totals.filter { $0.seconds < 1 }.map(\.title)

        guard !quiet.isEmpty else { return nil }
        return "quietest · \(quiet.joined(separator: " · ")) · no limits"
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: 12) {
                        chartPanel

                        if hasHistory {
                            totalsPanel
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
        .sheet(item: $selectedWeekday) { choice in
            WeekdayTimeDetailView(weekday: choice.id, events: events)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            (
                Text(">").foregroundStyle(Theme.green)
                + Text(" weekday time").foregroundStyle(Theme.text)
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

    private var chartPanel: some View {
        panel("LIMITED BY WEEKDAY") {
            if hasHistory {
                chart

                if let busiestText {
                    Text(busiestText)
                        .font(.mono(12))
                        .foregroundStyle(Theme.muted)
                        .padding(.top, 12)
                }

                if let quietWeekdaysText {
                    Text(quietWeekdaysText)
                        .font(.mono(11))
                        .foregroundStyle(Theme.muted)
                        .padding(.top, 4)
                }
            } else {
                Text("not enough history yet")
                    .font(.mono(13))
                    .foregroundStyle(Theme.muted)
                    .padding(.vertical, 6)
            }

            windowPicker
                .padding(.top, 10)
        }
    }

    /// The windows the bars count, opened at all windows.
    private var windowPicker: some View {
        HStack(spacing: 6) {
            choice("all windows", isSelected: focus == nil) {
                focus = nil
            }

            ForEach(UsagePeriod.allCases) { period in
                choice(period.shortTitle, isSelected: focus == period) {
                    focus = period
                }
            }

            Spacer(minLength: 0)
        }
    }

    private func choice(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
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

    private var chart: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(totals) { total in
                    Button {
                        selectedWeekday = WeekdayChoice(id: total.id)
                    } label: {
                        VStack(spacing: 6) {
                            if total.seconds >= 1 {
                                Text(RateLimitDuration.total(total.seconds))
                                    .font(.mono(12))
                                    .foregroundStyle(
                                        isBusiest(total)
                                            ? Theme.green
                                            : Theme.text.opacity(0.85)
                                    )
                            }

                            if isBusiest(total) {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(Theme.green)
                            }

                            RoundedRectangle(cornerRadius: 3)
                                .fill(barColor(for: total))
                                .frame(width: 26)
                                .frame(height: barHeight(for: total))
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(height: Self.chartHeight + 34, alignment: .bottom)
            .background(alignment: .bottom) {
                Rectangle()
                    .fill(Theme.hairline)
                    .frame(height: 1)
            }

            HStack(spacing: 10) {
                ForEach(totals) { total in
                    HStack(spacing: 4) {
                        Circle()
                            .fill(total.id == todayWeekday ? Theme.green : Color.clear)
                            .frame(width: 4, height: 4)

                        Text(total.initial)
                            .font(.mono(11))
                            .foregroundStyle(Theme.muted)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private var totalsPanel: some View {
        panel("TOTALS") {
            VStack(spacing: 0) {
                factRow("limited", value: limitedText)
                separator
                factRow("days", value: "\(WeekdayTimeView.periodDays)")
                separator
                factRow("last update", value: updatedText)
            }
        }
    }

    // MARK: - Notes

    private var note: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(Theme.green)
                .frame(width: 6, height: 6)

            Text("from the stored log · last four weeks")
                .font(.mono(11))
                .foregroundStyle(Theme.muted)

            Spacer(minLength: 0)
        }
        .padding(.leading, 4)
    }

    // MARK: - Actions

    /// The copy and share actions, offered while the log has limits.
    @ViewBuilder
    private var actions: some View {
        if hasHistory {
            HStack(spacing: 8) {
                Button(action: copySummary) {
                    actionLabel(
                        symbol: "doc.on.doc",
                        title: isCopied ? "copied" : "copy"
                    )
                }
                .buttonStyle(.plain)

                ShareLink(item: summaryText) {
                    actionLabel(symbol: "square.and.arrow.up", title: "share")
                }

                Spacer(minLength: 0)
            }
            .padding(.top, 2)
        }
    }

    private func actionLabel(symbol: String, title: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))

            Text(title)
                .font(.mono(12, .semibold))
        }
        .foregroundStyle(Theme.muted)
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(Theme.panel, in: Capsule())
        .overlay(
            Capsule()
                .stroke(Theme.hairline, lineWidth: 1)
        )
        .contentShape(Capsule())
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
                .font(.mono(15))
                .foregroundStyle(Theme.text)

            Spacer(minLength: 8)

            Text(value)
                .font(.mono(15, .semibold))
                .foregroundStyle(Theme.text)
        }
        .padding(.vertical, 11)
    }

    private var separator: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(height: 1)
    }

    // MARK: - Values

    private var todayWeekday: Int {
        Calendar.current.component(.weekday, from: Date())
    }

    private var limitedText: String {
        limitedSeconds >= 1 ? RateLimitDuration.total(limitedSeconds) : "none"
    }

    private var updatedText: String {
        guard let lastUpdated else { return "no update yet" }
        return lastUpdated.formatted(date: .omitted, time: .standard)
    }

    /// The busiest weekday reads green, a middling one amber, a quiet one grey.
    private func barColor(for total: WeekdayTotal) -> Color {
        guard let busiest, busiest.seconds > 0, total.seconds >= 1 else {
            return Color(hex: 0x3A3A3A)
        }

        let share = total.seconds / busiest.seconds
        if share >= 0.9 { return Theme.green }
        if share >= 0.3 { return Theme.amber }
        return Theme.muted
    }

    private func barHeight(for total: WeekdayTotal) -> CGFloat {
        guard let busiest, busiest.seconds > 0, total.seconds >= 1 else { return 3 }

        let share = total.seconds / busiest.seconds
        return max(6, Self.chartHeight * share)
    }

    // MARK: - Copy

    /// The weekdays and totals as the clipboard and the share sheet see them.
    private var summaryText: String {
        var lines: [String] = []

        let weekdayLines = totals.map { total in
            total.seconds >= 1
                ? "\(total.title) · \(RateLimitDuration.total(total.seconds)) limited"
                : "\(total.title) · no limits"
        }
        lines.append(weekdayLines.joined(separator: " · "))

        if let busiestText {
            lines.append(busiestText)
        }

        lines.append("limited: \(limitedText)")
        lines.append("updated: \(updatedText)")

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
