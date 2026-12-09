//
//  WeekdayWeeksDetailView.swift
//  OpenCode Go
//
//  One weekday's limited time in each of the last four weeks.
//

import SwiftUI
import UIKit

struct WeekdayWeeksDetailView: View {
    /// Calendar's weekday number: 1 is Sunday, 7 is Saturday.
    let weekday: Int
    let events: [RateLimitEvent]

    @Environment(\.dismiss) private var dismiss
    @State private var isCopied = false

    private static let nameFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        return formatter
    }()

    /// The weekday's name, as the sheet writes it.
    private var title: String {
        WeekdayWeeksDetailView.nameFormatter.weekdaySymbols[weekday - 1].lowercased()
    }

    /// One of the last four weeks and how long this weekday was limited in it.
    private struct WeekTotal: Identifiable {
        /// How many weeks before this one the week began: 0 is this week.
        let id: Int
        let title: String
        let seconds: TimeInterval
    }

    /// This weekday's four weeks, newest first.
    private var weeks: [WeekTotal] {
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)

        // Monday of the week that holds today.
        let todayWeekday = calendar.component(.weekday, from: today)
        let daysSinceMonday = (todayWeekday + 5) % 7
        guard let monday = calendar.date(byAdding: .day, value: -daysSinceMonday, to: today) else {
            return []
        }

        // The column this weekday keeps, Monday in the first one.
        let column = weekday == 1 ? 6 : weekday - 2

        return (0..<4).map { week in
            let offset = -(week * 7) + column
            let date = calendar.date(byAdding: .day, value: offset, to: monday) ?? today

            return WeekTotal(
                id: week,
                title: WeekdayWeeksDetailView.title(for: week),
                seconds: seconds(on: date, calendar: calendar, now: now)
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

    /// How long the windows were limited on one day.
    private func seconds(on day: Date, calendar: Calendar, now: Date) -> TimeInterval {
        guard let end = calendar.date(byAdding: .day, value: 1, to: day) else { return 0 }

        var total: TimeInterval = 0
        for event in events {
            let from = max(event.occurredAt, day)
            let to = min(event.endedAt ?? now, end)

            guard to > from else { continue }
            total += to.timeIntervalSince(from)
        }

        return total
    }

    private var totalSeconds: TimeInterval {
        weeks.reduce(0) { $0 + $1.seconds }
    }

    /// The week this weekday was limited most in.
    private var longest: WeekTotal? {
        weeks.max { $0.seconds < $1.seconds }
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: 12) {
                        weeksPanel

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

    private var weeksPanel: some View {
        panel("WEEKS · \(title.uppercased())") {
            if totalSeconds < 1 {
                Text("no limits that weekday")
                    .font(.mono(13))
                    .foregroundStyle(Theme.muted)
                    .padding(.vertical, 6)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(weeks.enumerated()), id: \.element.id) { index, week in
                        if index > 0 {
                            separator
                        }

                        row(for: week)
                    }

                    separator

                    Text(totalText)
                        .font(.mono(12))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 10)
                        .padding(.leading, 2)
                }
            }
        }
    }

    private func row(for week: WeekTotal) -> some View {
        HStack(spacing: 12) {
            Text(week.title)
                .font(.mono(15))
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(week.seconds >= 1 ? RateLimitDuration.total(week.seconds) : "0m")
                .font(.mono(15, .semibold))
                .foregroundStyle(tint(for: week))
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

    /// The copy and share actions, offered while the weekday has limits.
    @ViewBuilder
    private var actions: some View {
        if totalSeconds >= 1 {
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

    private var totalText: String {
        "\(weeks.count) weeks · \(RateLimitDuration.total(totalSeconds)) limited that weekday"
    }

    /// The biggest week reads green, a middling one amber, the rest plain.
    private func tint(for week: WeekTotal) -> Color {
        guard let longest, longest.seconds > 0, week.seconds >= 1 else { return Theme.text }

        let share = week.seconds / longest.seconds
        if share >= 0.99 { return Theme.green }
        if share >= 0.5 { return Theme.amber }
        return Theme.text
    }

    // MARK: - Copy

    /// The weekday's weeks as the clipboard and the share sheet see them.
    private var summaryText: String {
        var lines = ["\(title) · \(totalText)"]

        lines.append(contentsOf: weeks.map { week in
            let value = week.seconds >= 1 ? "\(RateLimitDuration.total(week.seconds)) limited" : "no limits"
            return "\(week.title) · \(value)"
        })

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
