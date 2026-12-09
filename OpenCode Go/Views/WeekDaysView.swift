//
//  WeekDaysView.swift
//  OpenCode Go
//
//  One week's limited time, day by day.
//

import SwiftUI
import UIKit

struct WeekDaysView: View {
    /// How many weeks before this one the week began: 0 is this week.
    let week: Int
    let events: [RateLimitEvent]

    @Environment(\.dismiss) private var dismiss
    @State private var isCopied = false
    /// The day whose row was copied, if any.
    @State private var copiedDay: Int?
    /// The window whose limits the rows count; nil is every window.
    @State private var focus: UsagePeriod?

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        return formatter
    }()

    /// The week's name, as the sheet writes it.
    private var title: String {
        WeekDaysView.title(for: week)
    }

    private static func title(for week: Int) -> String {
        switch week {
        case 0: return "this week"
        case 1: return "last week"
        default: return "\(week) weeks ago"
        }
    }

    /// One day of the week and how long it was limited.
    private struct DayTotal: Identifiable {
        /// Monday in the first row, so the rows keep their places.
        let id: Int
        let title: String
        let seconds: TimeInterval
    }

    // MARK: - Days

    /// The entries the chosen window contributes, or every entry for all windows.
    private var focusedEvents: [RateLimitEvent] {
        guard let focus else { return events }
        return events.filter { $0.period == focus }
    }

    /// The week's seven days, Monday first.
    private var days: [DayTotal] {
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)

        // Monday of the week that holds today, back to the chosen week.
        let weekday = calendar.component(.weekday, from: today)
        let daysSinceMonday = (weekday + 5) % 7
        guard let monday = calendar.date(byAdding: .day, value: -daysSinceMonday, to: today),
              let start = calendar.date(byAdding: .day, value: -(week * 7), to: monday) else {
            return []
        }

        return (0..<7).map { index in
            let date = calendar.date(byAdding: .day, value: index, to: start) ?? start
            let dayWeekday = calendar.component(.weekday, from: date)

            return DayTotal(
                id: index,
                title: WeekDaysView.dayFormatter.weekdaySymbols[dayWeekday - 1],
                seconds: seconds(on: date, calendar: calendar, now: now)
            )
        }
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

    private var totalSeconds: TimeInterval {
        days.reduce(0) { $0 + $1.seconds }
    }

    /// The day this week was limited most.
    private var busiest: DayTotal? {
        days.max { $0.seconds < $1.seconds }
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: 12) {
                        daysPanel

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
                + Text(" \(title)").foregroundStyle(Theme.text)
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
        panel("DAYS · \(title.uppercased())") {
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

                    Text(totalText)
                        .font(.mono(12))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 10)
                        .padding(.leading, 2)
                }
            } else {
                Text("no limits that week")
                    .font(.mono(13))
                    .foregroundStyle(Theme.muted)
                    .padding(.vertical, 6)
            }
        }
    }

    /// The windows the rows count, opened at all windows.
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

    private func row(for day: DayTotal) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                Text(day.title)
                    .font(.mono(15))
                    .foregroundStyle(Theme.text)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(day.seconds >= 1 ? RateLimitDuration.total(day.seconds) : "0m")
                    .font(.mono(15, .semibold))
                    .foregroundStyle(tint(for: day))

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

            if copiedDay == day.id {
                Text("copied")
                    .font(.mono(11))
                    .foregroundStyle(Theme.muted)
                    .padding(.leading, 4)
            }
        }
        .padding(.vertical, 11)
    }

    // MARK: - Notes

    private var note: some View {
        panel("NOTE") {
            HStack(spacing: 7) {
                Circle()
                    .fill(Theme.green)
                    .frame(width: 6, height: 6)

                Text("from the stored log · last four weeks")
                    .font(.mono(11))
                    .foregroundStyle(Theme.muted)

                Spacer(minLength: 0)
            }
        }
    }

    // MARK: - Actions

    /// The copy and share actions, offered while the week has limits.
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

    private var hasHistory: Bool {
        !focusedEvents.isEmpty
    }

    private var totalText: String {
        "\(days.count) days · \(RateLimitDuration.total(totalSeconds)) limited that week"
    }

    /// The busiest day reads green, a middling one amber, a quiet one plain.
    private func tint(for day: DayTotal) -> Color {
        guard let busiest, busiest.seconds > 0, day.seconds >= 1 else { return Theme.text }

        let share = day.seconds / busiest.seconds
        if share >= 0.99 { return Theme.green }
        if share >= 0.5 { return Theme.amber }
        return Theme.text
    }

    // MARK: - Copy

    /// The week as the clipboard and the share sheet see them.
    private var summaryText: String {
        var lines = days.map { day in
            let value = day.seconds >= 1 ? "\(RateLimitDuration.total(day.seconds)) limited" : "no limits"
            return "\(day.title) · \(value)"
        }

        lines.append(totalText)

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

    /// One day as the clipboard sees it: "Thursday · 25m limited".
    private func daySummaryText(_ day: DayTotal) -> String {
        day.seconds >= 1
            ? "\(day.title) · \(RateLimitDuration.total(day.seconds)) limited"
            : "\(day.title) · no limits"
    }

    /// Puts one day on the clipboard, with a muted "copied" under its row.
    private func copy(_ day: DayTotal) {
        UIPasteboard.general.string = daySummaryText(day)
        copiedDay = day.id

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            if copiedDay == day.id {
                copiedDay = nil
            }
        }
    }
}
