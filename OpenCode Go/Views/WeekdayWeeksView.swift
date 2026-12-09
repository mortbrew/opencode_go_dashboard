//
//  WeekdayWeeksView.swift
//  OpenCode Go
//
//  The last four weeks, each broken down by weekday.
//

import SwiftUI
import UIKit

struct WeekdayWeeksView: View {
    let events: [RateLimitEvent]
    let lastUpdated: Date?

    @Environment(\.dismiss) private var dismiss
    @State private var isCopied = false
    /// True while the whole sheet has just been copied.
    @State private var isCopiedAll = false
    /// The week whose row was copied, if any.
    @State private var copiedWeek: Int?
    /// The weekday whose bar was tapped, if any.
    @State private var selectedWeekday: WeekdayChoice?
    /// The week whose label was tapped, if any.
    @State private var selectedWeek: WeekChoice?
    /// The window whose limits the columns count; nil is every window.
    @State private var focus: UsagePeriod?
    /// True while the rows cover eight weeks instead of four.
    @State private var isEightWeeks = false

    /// A weekday opened from its bar.
    private struct WeekdayChoice: Identifiable {
        /// Calendar's weekday number.
        let id: Int
    }

    /// A week opened from its label.
    private struct WeekChoice: Identifiable {
        /// How many weeks before this one the week began: 0 is this week.
        let id: Int
    }

    /// The room the labels on the left take before the columns.
    private static let labelWidth: CGFloat = 92
    private static let chartHeight: CGFloat = 44
    private static let barWidth: CGFloat = 20
    /// The days each row covers.
    private static let weekDays = 7

    /// Monday through Sunday, as Calendar counts them (1 is Sunday).
    private static let weekOrder = [2, 3, 4, 5, 6, 7, 1]

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        return formatter
    }()

    /// One weekday inside one week and how long it was limited.
    private struct DayBar: Identifiable {
        /// Calendar's weekday number, so the columns keep their places.
        let id: Int
        let initial: String
        let seconds: TimeInterval
    }

    /// One of the last four weeks, its days Monday first.
    private struct WeekRow: Identifiable {
        /// How many weeks before this one the week began: 0 is this week.
        let id: Int
        let title: String
        let bars: [DayBar]
    }

    private static let quietFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = "d MMM yyyy"
        return formatter
    }()

    private static let dayLabelFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = "EEE d MMM"
        return formatter
    }()

    // MARK: - Weeks

    /// The entries the chosen window contributes, or every entry for all windows.
    private var focusedEvents: [RateLimitEvent] {
        guard let focus else { return events }
        return events.filter { $0.period == focus }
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

    /// The stretch the rows cover, in weeks.
    private var weekCount: Int {
        isEightWeeks ? 8 : 4
    }

    /// The last four or eight weeks, newest week first, Monday in the first column.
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

        for week in 0..<weekCount {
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

    /// The weeks, newest first, each with its seven weekdays.
    private var weeks: [WeekRow] {
        let all = days
        guard all.count == WeekdayWeeksView.weekDays * weekCount else { return [] }

        return (0..<weekCount).map { index in
            let start = index * WeekdayWeeksView.weekDays

            let bars = WeekdayWeeksView.weekOrder.enumerated().map { column, weekday in
                let symbol = WeekdayWeeksView.dayFormatter.weekdaySymbols[weekday - 1]

                return DayBar(
                    id: weekday,
                    initial: String(symbol.prefix(1)).uppercased(),
                    seconds: all[start + column].seconds
                )
            }

            return WeekRow(
                id: index,
                title: WeekdayWeeksView.title(for: index),
                bars: bars
            )
        }
    }

    private static func title(for week: Int) -> String {
        switch week {
        case 0: return "this week"
        case 1: return "last week"
        default: return "\(week) weeks ago"
        }
    }

    /// The time each weekday was limited across the four weeks.
    private var weekdayTotals: [Int: TimeInterval] {
        var sums: [Int: TimeInterval] = [:]

        for week in weeks {
            for bar in week.bars {
                sums[bar.id, default: 0] += bar.seconds
            }
        }

        return sums
    }

    private var limitedSeconds: TimeInterval {
        weekdayTotals.values.reduce(0, +)
    }

    /// The most limited time any one weekday had in the four weeks.
    private var busiestSeconds: TimeInterval {
        weekdayTotals.values.max() ?? 0
    }

    private var busiestTitle: String? {
        guard busiestSeconds >= 1 else { return nil }

        for weekday in WeekdayWeeksView.weekOrder {
            guard weekdayTotals[weekday, default: 0] >= busiestSeconds else { continue }
            return WeekdayWeeksView.dayFormatter.weekdaySymbols[weekday - 1]
        }

        return nil
    }

    private var busiestText: String? {
        guard let busiestTitle else { return nil }
        return "busiest · \(busiestTitle) · \(RateLimitDuration.total(busiestSeconds)) limited"
    }

    /// How long a week's seven columns add up to.
    private func total(of week: WeekRow) -> TimeInterval {
        week.bars.reduce(0) { $0 + $1.seconds }
    }

    /// The week with the most limited time, keeping the newest when two tie.
    private var busiestWeek: WeekRow? {
        var best: WeekRow?

        for week in weeks where total(of: week) >= 1 {
            if let current = best, total(of: current) >= total(of: week) {
                continue
            }

            best = week
        }

        return best
    }

    /// "busiest week · last week · 1h 12m limited", hidden when every week was quiet.
    private var busiestWeekText: String? {
        guard let busiestWeek else { return nil }
        return "busiest week · \(busiestWeek.title) · \(RateLimitDuration.total(total(of: busiestWeek))) limited"
    }

    /// The quiet line, shown when none of the four weeks has any limited time.
    private var quietText: String? {
        guard limitedSeconds < 1 else { return nil }
        guard let oldest = focusedEvents.map({ $0.occurredAt }).min() else { return nil }

        return "all quiet · no limits since \(WeekdayWeeksView.quietFormatter.string(from: oldest))"
    }

    /// The single day with the most limited time, keeping the oldest when two tie.
    private var busiestDay: (date: Date, seconds: TimeInterval)? {
        var best: (date: Date, seconds: TimeInterval)?

        for day in days where day.seconds >= 1 {
            if let current = best, current.seconds >= day.seconds {
                continue
            }

            best = day
        }

        return best
    }

    /// "busiest day · Thu 20 Nov · 1h 20m limited", hidden when every day was quiet.
    private var busiestDayText: String? {
        guard let busiestDay else { return nil }

        let label = WeekdayWeeksView.dayLabelFormatter.string(from: busiestDay.date)
        return "busiest day · \(label) · \(RateLimitDuration.total(busiestDay.seconds)) limited"
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: 12) {
                        weeksPanel

                        if let quietText {
                            Text(quietText)
                                .font(.mono(11))
                                .foregroundStyle(Theme.muted)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.leading, 4)
                        }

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
            WeekdayWeeksDetailView(weekday: choice.id, events: events)
        }
        .sheet(item: $selectedWeek) { choice in
            WeekDaysView(week: choice.id, events: events)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            (
                Text(">").foregroundStyle(Theme.green)
                + Text(" weeks").foregroundStyle(Theme.text)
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

    private var weeksPanel: some View {
        panel("LIMITED BY WEEKDAY") {
            if hasHistory {
                weekdayHeader

                windowPicker
                    .padding(.top, 8)

                periodPicker
                    .padding(.top, 6)

                VStack(spacing: 0) {
                    ForEach(weeks) { week in
                        if week.id > 0 {
                            separator
                        }

                        weekRow(week)
                    }
                }
                .padding(.top, 6)

                if let busiestDayText {
                    Text(busiestDayText)
                        .font(.mono(12))
                        .foregroundStyle(Theme.muted)
                        .padding(.top, 12)
                }

                if let busiestWeekText {
                    Text(busiestWeekText)
                        .font(.mono(12))
                        .foregroundStyle(Theme.muted)
                        .padding(.top, 12)
                }

                if let busiestText {
                    Text(busiestText)
                        .font(.mono(12))
                        .foregroundStyle(Theme.muted)
                        .padding(.top, 4)
                }
            } else {
                Text("not enough history yet")
                    .font(.mono(13))
                    .foregroundStyle(Theme.muted)
                    .padding(.vertical, 6)
            }
        }
    }

    /// The weekday letters above the columns, Monday first.
    private var weekdayHeader: some View {
        HStack(spacing: 10) {
            Color.clear
                .frame(width: WeekdayWeeksView.labelWidth, height: 1)

            HStack(spacing: 10) {
                ForEach(weeks.first?.bars ?? [], id: \.id) { bar in
                    Text(bar.initial)
                        .font(.mono(11))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(maxWidth: .infinity)

            // The room the rows' copy actions take, so the letters stay over their columns.
            Color.clear
                .frame(width: 22, height: 1)
        }
    }

    /// The windows the columns count, opened at all windows.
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

    /// The stretch the rows cover, opened at four weeks.
    private var periodPicker: some View {
        HStack(spacing: 6) {
            choice("4 weeks", isSelected: !isEightWeeks) {
                isEightWeeks = false
            }

            choice("8 weeks", isSelected: isEightWeeks) {
                isEightWeeks = true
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

    private func weekRow(_ week: WeekRow) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                Button {
                    selectedWeek = WeekChoice(id: week.id)
                } label: {
                    Text(week.title)
                        .font(.mono(15))
                        .foregroundStyle(Theme.text)
                        .frame(width: WeekdayWeeksView.labelWidth, alignment: .leading)
                        .frame(minHeight: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("open this week's days")

                HStack(spacing: 10) {
                    ForEach(week.bars) { bar in
                        column(for: bar, tallest: tallest(in: week))
                    }
                }
                .frame(maxWidth: .infinity)

                Button {
                    copy(week)
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("copy this week")
            }

            if copiedWeek == week.id {
                Text("copied")
                    .font(.mono(11))
                    .foregroundStyle(Theme.muted)
                    .padding(.leading, 4)
            }
        }
    }

    /// The column of one weekday: its sum, its bar and the tick under it.
    private func column(for bar: DayBar, tallest: DayBar?) -> some View {
        Button {
            selectedWeekday = WeekdayChoice(id: bar.id)
        } label: {
            VStack(spacing: 4) {
                if let tallest, tallest.id == bar.id, bar.seconds >= 1 {
                    Text(RateLimitDuration.total(bar.seconds))
                        .font(.mono(11))
                        .foregroundStyle(Theme.green)
                }

                RoundedRectangle(cornerRadius: 3)
                    .fill(barColor(for: bar))
                    .frame(width: WeekdayWeeksView.barWidth, height: barHeight(for: bar))

                RoundedRectangle(cornerRadius: 1)
                    .fill(Theme.muted.opacity(0.7))
                    .frame(width: WeekdayWeeksView.barWidth, height: 2)
            }
            .frame(maxWidth: .infinity)
            .frame(height: WeekdayWeeksView.chartHeight + 24, alignment: .bottom)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// The biggest column of a week, whose sum is written above it.
    private func tallest(in week: WeekRow) -> DayBar? {
        week.bars.max { $0.seconds < $1.seconds }
    }

    private var totalsPanel: some View {
        panel("TOTALS") {
            VStack(spacing: 0) {
                factRow("limited", value: limitedText)
                separator
                factRow("weeks", value: "\(weeks.count)")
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

            Text(isEightWeeks ? "from the stored log · last eight weeks" : "from the stored log · last four weeks")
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

                Button(action: copyAllWeeks) {
                    actionLabel(
                        symbol: "square.on.square",
                        title: isCopiedAll ? "copied" : "copy all"
                    )
                }
                .buttonStyle(.plain)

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

    private var limitedText: String {
        limitedSeconds >= 1 ? RateLimitDuration.total(limitedSeconds) : "none"
    }

    private var updatedText: String {
        guard let lastUpdated else { return "no update yet" }
        return lastUpdated.formatted(date: .omitted, time: .standard)
    }

    /// The busiest weekday reads green, a middling one amber, a quiet one grey.
    private func barColor(for bar: DayBar) -> Color {
        guard busiestSeconds > 0, bar.seconds >= 1 else {
            return Color(hex: 0x262626)
        }

        let share = bar.seconds / busiestSeconds
        if share >= 0.9 { return Theme.green }
        if share >= 0.3 { return Theme.amber }
        return Theme.muted
    }

    private func barHeight(for bar: DayBar) -> CGFloat {
        guard busiestSeconds > 0, bar.seconds >= 1 else { return 4 }

        let share = bar.seconds / busiestSeconds
        return max(6, WeekdayWeeksView.chartHeight * share)
    }

    // MARK: - Copy

    /// The four weeks as the clipboard and the share sheet see them.
    private var summaryText: String {
        var lines: [String] = []

        let weekLines = weeks.map { week in
            let parts = week.bars.filter { $0.seconds >= 1 }.map { bar in
                let title = WeekdayWeeksView.dayFormatter.weekdaySymbols[bar.id - 1]
                return "\(title) \(RateLimitDuration.total(bar.seconds))"
            }

            guard !parts.isEmpty else { return "\(week.title) · no limits" }
            return "\(week.title) · \(parts.joined(separator: " · "))"
        }
        lines.append(contentsOf: weekLines)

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

    /// One week as the clipboard sees it: "last week · Thursday 1h 20m · Wednesday 40m".
    private func weekSummaryText(_ week: WeekRow) -> String {
        let parts = week.bars.filter { $0.seconds >= 1 }.map { bar in
            let title = WeekdayWeeksView.dayFormatter.weekdaySymbols[bar.id - 1]
            return "\(title) \(RateLimitDuration.total(bar.seconds))"
        }

        guard !parts.isEmpty else { return "\(week.title) · no limits" }
        return "\(week.title) · \(parts.joined(separator: " · "))"
    }

    /// Puts one week on the clipboard, with a muted "copied" under its row.
    private func copy(_ week: WeekRow) {
        UIPasteboard.general.string = weekSummaryText(week)
        copiedWeek = week.id

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            if copiedWeek == week.id {
                copiedWeek = nil
            }
        }
    }

    /// Every week, the busiest week and the busiest weekday as "copy all" sees them.
    private var allWeeksText: String {
        var lines = weeks.map { weekSummaryText($0) }

        if let busiestWeekText {
            lines.append(busiestWeekText)
        }

        if let busiestText {
            lines.append(busiestText)
        }

        return lines.joined(separator: "\n")
    }

    /// Puts every week on the clipboard, with the muted "copied" for two seconds.
    private func copyAllWeeks() {
        UIPasteboard.general.string = allWeeksText
        isCopiedAll = true

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            isCopiedAll = false
        }
    }
}
