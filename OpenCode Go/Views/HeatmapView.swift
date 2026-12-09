//
//  HeatmapView.swift
//  OpenCode Go
//
//  The last four weeks, one square per day, tinted by the time limited.
//

import SwiftUI
import UIKit

struct HeatmapView: View {
    let events: [RateLimitEvent]

    @Environment(\.dismiss) private var dismiss
    @State private var isCopied = false
    /// The day whose square was tapped, if any.
    @State private var selectedDay: HeatDay?

    /// Monday through Sunday, as Calendar counts them (1 is Sunday).
    private static let weekOrder = [2, 3, 4, 5, 6, 7, 1]
    /// The days the grid covers.
    private static let weeks = 4

    private static let columns = Array(
        repeating: GridItem(.flexible(), spacing: 6),
        count: 7
    )

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = "EEE d MMM"
        return formatter
    }()

    /// One day of the grid.
    private struct HeatDay: Identifiable {
        let date: Date
        let seconds: TimeInterval

        var id: Date { date }
    }

    // MARK: - Days

    /// The last four weeks of days, newest week first, Monday in the first column.
    private var days: [HeatDay] {
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)

        // Monday of the week that holds today.
        let weekday = calendar.component(.weekday, from: today)
        let daysSinceMonday = (weekday + 5) % 7
        guard let monday = calendar.date(byAdding: .day, value: -daysSinceMonday, to: today) else {
            return []
        }

        var result: [HeatDay] = []

        for week in 0..<HeatmapView.weeks {
            for day in 0..<7 {
                let offset = -(week * 7) + day
                guard let date = calendar.date(byAdding: .day, value: offset, to: monday) else { continue }
                result.append(HeatDay(date: date, seconds: seconds(on: date, calendar: calendar, now: now)))
            }
        }

        return result
    }

    private var hasHistory: Bool {
        !events.isEmpty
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

    /// The day in the grid with the most limited time, if any has any.
    private var busiest: HeatDay? {
        days.filter { $0.seconds >= 1 }.max { $0.seconds < $1.seconds }
    }

    private var busiestText: String? {
        guard let busiest else { return nil }
        let day = HeatmapView.dayFormatter.string(from: busiest.date)
        return "busiest · \(day) · \(RateLimitDuration.total(busiest.seconds)) limited"
    }

    /// The longest run of days in a row that all had limited time, if any.
    private var runText: String? {
        let ordered = days.sorted { $0.date < $1.date }

        var best: (start: Date, end: Date, length: Int)?
        var runStart: Date?
        var length = 0

        for day in ordered {
            guard day.seconds >= 1 else {
                runStart = nil
                length = 0
                continue
            }

            if runStart == nil { runStart = day.date }
            length += 1

            guard length >= 2, let start = runStart else { continue }

            if let current = best {
                if length > current.length {
                    best = (start, day.date, length)
                }
            } else {
                best = (start, day.date, length)
            }
        }

        guard let best else { return nil }

        let from = HeatmapView.dayFormatter.string(from: best.start)
        let to = HeatmapView.dayFormatter.string(from: best.end)
        return "longest run · \(best.length) days in a row · from \(from) to \(to)"
    }

    /// Each week's total limited time, newest first.
    private var weekTotalsText: String {
        var parts: [String] = []

        for week in 0..<HeatmapView.weeks {
            let from = week * 7
            let to = min(from + 7, days.count)
            guard from < to else { continue }

            let total = days[from..<to].reduce(0) { $0 + $1.seconds }
            let value = total >= 1 ? RateLimitDuration.total(total) : "quiet"

            switch week {
            case 0:
                parts.append("this week \(value)")
            case 1:
                parts.append("last week \(value)")
            default:
                parts.append(value)
            }
        }

        return parts.joined(separator: " · ")
    }

    /// The week with the most limited time, if any week had any.
    private var busiestWeekText: String? {
        var best: (label: String, seconds: TimeInterval)?

        for week in 0..<HeatmapView.weeks {
            let from = week * 7
            let to = min(from + 7, days.count)
            guard from < to else { continue }

            let total = days[from..<to].reduce(0) { $0 + $1.seconds }
            guard total >= 1 else { continue }

            let label: String
            switch week {
            case 0:
                label = "this week"
            case 1:
                label = "last week"
            default:
                label = "\(week) weeks ago"
            }

            if let current = best {
                if total > current.seconds {
                    best = (label, total)
                }
            } else {
                best = (label, total)
            }
        }

        guard let best else { return nil }
        return "busiest week · \(best.label) · \(RateLimitDuration.total(best.seconds)) limited"
    }

    /// The average limited time of the days that had a limit, if any had one.
    private var averageText: String? {
        let limited = days.filter { $0.seconds >= 1 }
        guard !limited.isEmpty else { return nil }

        let total = limited.reduce(0) { $0 + $1.seconds }
        let average = total / Double(limited.count)
        return "average · \(RateLimitDuration.total(average)) per limited day"
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: 12) {
                        gridPanel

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
        .sheet(item: $selectedDay) { day in
            HeatmapDayView(day: day.date, events: events)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            (
                Text(">").foregroundStyle(Theme.green)
                + Text(" heatmap").foregroundStyle(Theme.text)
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

    private var gridPanel: some View {
        panel("LAST FOUR WEEKS") {
            if hasHistory {
                initials

                LazyVGrid(columns: HeatmapView.columns, spacing: 6) {
                    ForEach(days) { day in
                        Button {
                            selectedDay = day
                        } label: {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(tint(for: day))
                                .aspectRatio(1, contentMode: .fit)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 8)

                legend
                    .padding(.top, 14)

                if let busiestText {
                    Text(busiestText)
                        .font(.mono(12))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 10)
                        .padding(.leading, 2)
                }

                if let runText {
                    Text(runText)
                        .font(.mono(11))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 4)
                        .padding(.leading, 2)
                }

                Text(weekTotalsText)
                    .font(.mono(11))
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)
                    .padding(.leading, 2)

                if let averageText {
                    Text(averageText)
                        .font(.mono(11))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 4)
                        .padding(.leading, 2)
                }

                if let busiestWeekText {
                    Text(busiestWeekText)
                        .font(.mono(11))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 4)
                        .padding(.leading, 2)
                }
            } else {
                Text("not enough history yet")
                    .font(.mono(13))
                    .foregroundStyle(Theme.muted)
                    .padding(.vertical, 6)
            }
        }
    }

    private var initials: some View {
        HStack(spacing: 6) {
            ForEach(HeatmapView.weekOrder, id: \.self) { weekday in
                Text(String(HeatmapView.symbol(for: weekday).prefix(1)))
                    .font(.mono(11))
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var legend: some View {
        HStack(spacing: 18) {
            legendItem(color: Color(hex: 0x1E1E1E), title: "quiet")
            legendItem(color: Theme.muted, title: "some")
            legendItem(color: Theme.green, title: "all day")

            Spacer(minLength: 0)
        }
        .padding(.leading, 2)
    }

    private func legendItem(color: Color, title: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 4)
                .fill(color)
                .frame(width: 14, height: 14)

            Text(title)
                .font(.mono(12))
                .foregroundStyle(Theme.muted)
        }
    }

    // MARK: - Notes

    private var note: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(Theme.green)
                .frame(width: 6, height: 6)

            Text("from the stored log · last twenty-eight days")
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

    // MARK: - Values

    private static func symbol(for weekday: Int) -> String {
        let formatter = HeatmapView.dayFormatter
        return formatter.weekdaySymbols[weekday - 1]
    }

    /// A quiet day stays near black, a limited one reads grey, amber, then green.
    private func tint(for day: HeatDay) -> Color {
        if day.seconds < 1 { return Color(hex: 0x1E1E1E) }
        if day.seconds < 1_800 { return Theme.muted }
        if day.seconds < 3_600 { return Theme.amber }
        return Theme.green
    }

    // MARK: - Copy

    /// The grid as the clipboard and the share sheet see them.
    private var summaryText: String {
        var lines = days.compactMap { day -> String? in
            guard day.seconds >= 1 else { return nil }
            let stamp = HeatmapView.dayFormatter.string(from: day.date)
            return "\(stamp) · \(RateLimitDuration.total(day.seconds)) limited"
        }

        if let busiestText {
            lines.append(busiestText)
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
