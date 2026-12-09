//
//  WeekdayTimeDetailView.swift
//  OpenCode Go
//
//  One weekday's days in the last four weeks, and how long each was limited.
//

import SwiftUI
import UIKit

struct WeekdayTimeDetailView: View {
    /// Calendar's weekday number: 1 is Sunday, 7 is Saturday.
    let weekday: Int
    let events: [RateLimitEvent]

    @Environment(\.dismiss) private var dismiss
    @State private var isCopied = false

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = "d MMM"
        return formatter
    }()

    private static let nameFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        return formatter
    }()

    /// The weekday's name, as the sheet writes it.
    private var title: String {
        WeekdayTimeDetailView.nameFormatter.weekdaySymbols[weekday - 1].lowercased()
    }

    /// One day of that weekday and how long it was limited.
    private struct DayTotal: Identifiable {
        let date: Date
        let seconds: TimeInterval

        var id: Date { date }
    }

    /// That weekday's days in the last four weeks, newest first.
    private var days: [DayTotal] {
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)

        // Monday of the week that holds today.
        let todayWeekday = calendar.component(.weekday, from: today)
        let daysSinceMonday = (todayWeekday + 5) % 7
        guard let monday = calendar.date(byAdding: .day, value: -daysSinceMonday, to: today) else {
            return []
        }

        var result: [DayTotal] = []

        for offset in (-21)..<7 {
            guard let date = calendar.date(byAdding: .day, value: offset, to: monday),
                  calendar.component(.weekday, from: date) == weekday else { continue }

            let seconds = limitSeconds(on: date, calendar: calendar, now: now)
            guard seconds >= 1 else { continue }

            result.append(DayTotal(date: date, seconds: seconds))
        }

        return result.sorted { $0.date > $1.date }
    }

    /// How long the windows were limited on one day.
    private func limitSeconds(on day: Date, calendar: Calendar, now: Date) -> TimeInterval {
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
        days.reduce(0) { $0 + $1.seconds }
    }

    private var longest: DayTotal? {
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
            if days.isEmpty {
                Text("no limits that weekday")
                    .font(.mono(13))
                    .foregroundStyle(Theme.muted)
                    .padding(.vertical, 6)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                        if index > 0 {
                            separator
                        }

                        row(for: day)
                    }

                    separator

                    Text(countText)
                        .font(.mono(12))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 10)
                        .padding(.leading, 2)

                    Text(totalText)
                        .font(.mono(12))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 2)
                        .padding(.leading, 2)
                }
            }
        }
    }

    private func row(for day: DayTotal) -> some View {
        HStack(spacing: 12) {
            Text(WeekdayTimeDetailView.dayFormatter.string(from: day.date))
                .font(.mono(15))
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(RateLimitDuration.total(day.seconds))
                .font(.mono(15, .semibold))
                .foregroundStyle(tint(for: day))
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
        if !days.isEmpty {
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

    private var countText: String {
        days.count == 1 ? "1 day · newest first" : "\(days.count) days · newest first"
    }

    private var totalText: String {
        "\(RateLimitDuration.total(totalSeconds)) limited that weekday"
    }

    /// The longest day reads green, a middling one amber, the rest plain.
    private func tint(for day: DayTotal) -> Color {
        guard let longest, longest.seconds > 0 else { return Theme.text }

        let share = day.seconds / longest.seconds
        if share >= 0.99 { return Theme.green }
        if share >= 0.5 { return Theme.amber }
        return Theme.text
    }

    // MARK: - Copy

    /// The weekday's days as the clipboard and the share sheet see them.
    private var summaryText: String {
        var lines = ["\(title) · \(totalText)"]

        lines.append(contentsOf: days.map { day in
            let stamp = WeekdayTimeDetailView.dayFormatter.string(from: day.date)
            return "\(stamp) · \(RateLimitDuration.total(day.seconds)) limited"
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
