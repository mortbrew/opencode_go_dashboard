//
//  WeekCompareView.swift
//  OpenCode Go
//
//  This week's limited time beside last week's, weekday by weekday.
//

import SwiftUI
import UIKit

struct WeekCompareView: View {
    let events: [RateLimitEvent]

    @Environment(\.dismiss) private var dismiss
    @State private var isCopied = false
    /// The window whose limits both weeks count; nil is every window.
    @State private var focus: UsagePeriod?
    /// The weekday whose row was copied, if any.
    @State private var copiedDay: Int?
    /// The weekday whose row was tapped, if any.
    @State private var selectedWeekday: WeekdayChoice?

    /// A weekday opened from its row.
    private struct WeekdayChoice: Identifiable {
        /// Calendar's weekday number.
        let id: Int
    }

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        return formatter
    }()

    /// One weekday with both weeks' limited time.
    private struct DayCompare: Identifiable {
        /// Monday in the first row, so the rows keep their places.
        let id: Int
        let title: String
        let thisWeek: TimeInterval
        let lastWeek: TimeInterval

        /// How much this week has more, or less, than last week.
        var change: TimeInterval {
            thisWeek - lastWeek
        }
    }

    /// The seven days Monday first, with both weeks' limited time.
    private var days: [DayCompare] {
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)

        // Monday of the week that holds today.
        let weekday = calendar.component(.weekday, from: today)
        let daysSinceMonday = (weekday + 5) % 7
        guard let monday = calendar.date(byAdding: .day, value: -daysSinceMonday, to: today) else {
            return []
        }

        return (0..<7).map { index in
            let thisDate = calendar.date(byAdding: .day, value: index, to: monday) ?? today
            let lastDate = calendar.date(byAdding: .day, value: index - 7, to: monday) ?? today

            let dayWeekday = calendar.component(.weekday, from: thisDate)

            return DayCompare(
                id: index,
                title: WeekCompareView.dayFormatter.weekdaySymbols[dayWeekday - 1],
                thisWeek: seconds(on: thisDate, calendar: calendar, now: now),
                lastWeek: seconds(on: lastDate, calendar: calendar, now: now)
            )
        }
    }

    // MARK: - Days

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

    private var thisWeekSeconds: TimeInterval {
        days.reduce(0) { $0 + $1.thisWeek }
    }

    private var lastWeekSeconds: TimeInterval {
        days.reduce(0) { $0 + $1.lastWeek }
    }

    private var hasHistory: Bool {
        !focusedEvents.isEmpty
    }

    /// The weekday this week was limited most, if any.
    private var busiest: DayCompare? {
        days.filter { $0.thisWeek >= 1 }.max { $0.thisWeek < $1.thisWeek }
    }

    private var busiestText: String? {
        guard let busiest else { return nil }
        return "busiest · \(busiest.title) · \(RateLimitDuration.total(busiest.thisWeek)) this week"
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: 12) {
                        daysPanel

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
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            (
                Text(">").foregroundStyle(Theme.green)
                + Text(" week compare").foregroundStyle(Theme.text)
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
        panel("THIS WEEK AND LAST WEEK") {
            if hasHistory {
                windowPicker
                    .padding(.bottom, 8)

                VStack(spacing: 0) {
                    ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                        if index > 0 {
                            separator
                        }

                        row(for: day)
                    }

                    separator

                    if let busiestText {
                        Text(busiestText)
                            .font(.mono(12))
                            .foregroundStyle(Theme.muted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 10)
                            .padding(.leading, 2)
                    }
                }
            } else {
                Text("no history yet")
                    .font(.mono(13))
                    .foregroundStyle(Theme.muted)
                    .padding(.vertical, 6)
            }
        }
    }

    /// The windows both weeks count, opened at all windows.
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

    private func row(for day: DayCompare) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                Button {
                    selectedWeekday = WeekdayChoice(id: WeekCompareView.calendarWeekday(for: day.id))
                } label: {
                    HStack(spacing: 12) {
                        Text(day.title)
                            .font(.mono(15))
                            .foregroundStyle(Theme.text)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        Text(timeText(day.thisWeek))
                            .font(.mono(15, .semibold))
                            .foregroundStyle(Theme.text)
                            .frame(width: 70, alignment: .trailing)

                        Text(timeText(day.lastWeek))
                            .font(.mono(15))
                            .foregroundStyle(Theme.muted)
                            .frame(width: 62, alignment: .trailing)

                        Text(changeText(day.change))
                            .font(.mono(15, .semibold))
                            .foregroundStyle(changeTint(day.change))
                            .frame(width: 62, alignment: .trailing)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("open this weekday's weeks")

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
                .accessibilityLabel("copy this weekday")
            }

            if copiedDay == day.id {
                Text("copied")
                    .font(.mono(11))
                    .foregroundStyle(Theme.muted)
                    .padding(.leading, 4)
            }
        }
        .padding(.vertical, 11)
    }

    /// Calendar's weekday number of a row, Monday in the first one.
    private static func calendarWeekday(for index: Int) -> Int {
        index == 6 ? 1 : index + 2
    }

    private var totalsPanel: some View {
        panel("TOTALS") {
            VStack(spacing: 0) {
                totalRow("this week", value: timeText(thisWeekSeconds), tint: Theme.text)
                separator
                totalRow("last week", value: timeText(lastWeekSeconds), tint: Theme.muted)
                separator
                totalRow(
                    "change",
                    value: changeText(thisWeekSeconds - lastWeekSeconds),
                    tint: changeTint(thisWeekSeconds - lastWeekSeconds)
                )
            }
        }
    }

    private func totalRow(_ title: String, value: String, tint: Color) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.mono(15))
                .foregroundStyle(Theme.text)

            Spacer(minLength: 8)

            Text(value)
                .font(.mono(15, .semibold))
                .foregroundStyle(tint)
        }
        .padding(.vertical, 11)
    }

    // MARK: - Notes

    private var note: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(Theme.green)
                .frame(width: 6, height: 6)

            Text("from the stored log · this and last week")
                .font(.mono(11))
                .foregroundStyle(Theme.muted)

            Spacer(minLength: 0)
        }
        .padding(.leading, 4)
    }

    // MARK: - Actions

    /// The copy and share actions, offered while either week has limits.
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

    private var separator: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(height: 1)
    }

    // MARK: - Values

    private func timeText(_ seconds: TimeInterval) -> String {
        seconds >= 1 ? RateLimitDuration.total(seconds) : "0m"
    }

    /// "+10m" when this week is larger, "−10m" when smaller, "—" when even.
    private func changeText(_ change: TimeInterval) -> String {
        let seconds = Int(change.rounded())

        if seconds > 0 { return "+\(RateLimitDuration.total(TimeInterval(seconds)))" }
        if seconds < 0 { return "−\(RateLimitDuration.total(TimeInterval(-seconds)))" }
        return "—"
    }

    /// A larger week reads green, a smaller one amber, an even one grey.
    private func changeTint(_ change: TimeInterval) -> Color {
        let seconds = Int(change.rounded())

        if seconds > 0 { return Theme.green }
        if seconds < 0 { return Theme.amber }
        return Theme.muted
    }

    // MARK: - Copy

    /// The two weeks as the clipboard and the share sheet see them.
    private var summaryText: String {
        var lines = days.map { day in
            "\(day.title) · \(timeText(day.thisWeek)) this week · \(timeText(day.lastWeek)) last week · \(changeText(day.change))"
        }

        if let busiestText {
            lines.append(busiestText)
        }

        lines.append("this week: \(timeText(thisWeekSeconds))")
        lines.append("last week: \(timeText(lastWeekSeconds))")
        lines.append("change: \(changeText(thisWeekSeconds - lastWeekSeconds))")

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

    /// One weekday as the clipboard sees it: "Thursday · 1h 20m this week · 40m last week · +40m".
    private func rowSummaryText(_ day: DayCompare) -> String {
        guard day.thisWeek >= 1 || day.lastWeek >= 1 else { return "\(day.title) · no limits" }

        return "\(day.title) · \(timeText(day.thisWeek)) this week · \(timeText(day.lastWeek)) last week · \(changeText(day.change))"
    }

    /// Puts one weekday on the clipboard, with a muted "copied" under its row.
    private func copy(_ day: DayCompare) {
        UIPasteboard.general.string = rowSummaryText(day)
        copiedDay = day.id

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            if copiedDay == day.id {
                copiedDay = nil
            }
        }
    }
}
