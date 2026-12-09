//
//  WeekdayView.swift
//  OpenCode Go
//
//  The last seven days of limits, rounded to their busiest weekday.
//

import SwiftUI
import UIKit

struct WeekdayView: View {
    let events: [RateLimitEvent]
    let lastUpdated: Date?

    @Environment(\.dismiss) private var dismiss
    @State private var isCopied = false
    /// True while the bars cover four weeks instead of one.
    @State private var isFourWeeks = false
    /// The window whose limits the bars count; nil is every window.
    @State private var focus: UsagePeriod?
    /// The weekday whose limits are open, if any.
    @State private var selectedWeekday: WeekdaySelection?

    /// A weekday opened from its bar.
    private struct WeekdaySelection: Identifiable {
        /// Calendar's weekday number.
        let id: Int
    }

    private static let chartHeight: CGFloat = 104
    /// The seven-day week the sheet compares against, in days.
    private static let weekDays = 7

    /// Monday through Sunday, as Calendar counts them (1 is Sunday).
    private static let weekOrder = [2, 3, 4, 5, 6, 7, 1]

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        return formatter
    }()

    /// One weekday of the last seven days.
    private struct WeekdaySlot: Identifiable {
        /// Calendar's weekday number, so the bars keep their places.
        let id: Int
        let title: String
        let count: Int

        /// The single letter under the bar.
        var initial: String {
            String(title.prefix(1))
        }
    }

    // MARK: - Weekdays

    /// The stretch the bars cover, in days.
    private var periodDays: Int {
        isFourWeeks ? WeekdayView.weekDays * 4 : WeekdayView.weekDays
    }

    /// The entries the chosen window contributes, or every entry for all windows.
    private var focusedEvents: [RateLimitEvent] {
        guard let focus else { return events }
        return events.filter { $0.period == focus }
    }

    /// The limits of the chosen stretch, counted by weekday, Monday first.
    private var slots: [WeekdaySlot] {
        let calendar = Calendar.current
        let stretchStart = Date().addingTimeInterval(-Double(periodDays) * 86_400)

        var counts: [Int: Int] = [:]
        for event in focusedEvents where event.occurredAt >= stretchStart {
            let weekday = calendar.component(.weekday, from: event.occurredAt)
            counts[weekday, default: 0] += 1
        }

        return WeekdayView.weekOrder.map { weekday in
            WeekdaySlot(
                id: weekday,
                title: WeekdayView.dayFormatter.weekdaySymbols[weekday - 1],
                count: counts[weekday] ?? 0
            )
        }
    }

    private var limitCount: Int {
        slots.reduce(0) { $0 + $1.count }
    }

    private var hasHistory: Bool {
        limitCount > 0
    }

    /// The weekday with the most limits, keeping Monday first when two tie.
    private var busiest: WeekdaySlot? {
        var best: WeekdaySlot?

        for slot in slots where slot.count > 0 {
            if let current = best {
                if slot.count > current.count {
                    best = slot
                }
            } else {
                best = slot
            }
        }

        return best
    }

    private var busiestText: String? {
        guard let busiest else { return nil }
        return "busiest · \(busiest.title) · \(countText(for: busiest.count))"
    }

    /// The weekday that has gone longest without a limit, and how long that has been.
    private var quietestText: String? {
        guard limitCount > 0 else { return nil }

        let calendar = Calendar.current
        let stretchStart = Date().addingTimeInterval(-Double(periodDays) * 86_400)

        var newest: [Int: Date] = [:]
        for event in focusedEvents where event.occurredAt >= stretchStart {
            let weekday = calendar.component(.weekday, from: event.occurredAt)
            if let current = newest[weekday], current >= event.occurredAt { continue }
            newest[weekday] = event.occurredAt
        }

        var quietest: Int?
        for weekday in WeekdayView.weekOrder {
            guard let date = newest[weekday] else { continue }

            if let current = quietest, let currentDate = newest[current], date >= currentDate {
                continue
            }

            quietest = weekday
        }

        guard let quietest, let date = newest[quietest] else { return nil }

        let title = WeekdayView.dayFormatter.weekdaySymbols[quietest - 1]
        let ago = RateLimitDuration.total(Date().timeIntervalSince(date))
        return "quietest · \(title) · \(ago)"
    }

    /// The limits of the seven days before this week, counted by weekday.
    private var previousCounts: [Int: Int] {
        let calendar = Calendar.current
        let now = Date()
        let to = now.addingTimeInterval(-Double(WeekdayView.weekDays) * 86_400)
        let from = to.addingTimeInterval(-Double(WeekdayView.weekDays) * 86_400)

        var counts: [Int: Int] = [:]
        for event in focusedEvents where event.occurredAt >= from && event.occurredAt < to {
            let weekday = calendar.component(.weekday, from: event.occurredAt)
            counts[weekday, default: 0] += 1
        }

        return counts
    }

    private var previousCount: Int {
        previousCounts.values.reduce(0, +)
    }

    /// Last week's busiest weekday, keeping Monday first when two tie.
    private var previousBusiest: Int? {
        var best: Int?

        for weekday in WeekdayView.weekOrder {
            let count = previousCounts[weekday] ?? 0
            guard count > 0 else { continue }

            if let current = best {
                if count > (previousCounts[current] ?? 0) {
                    best = weekday
                }
            } else {
                best = weekday
            }
        }

        return best
    }

    /// Last week's own numbers beside how this week compares, if either has any.
    private var previousText: String? {
        guard limitCount > 0 || previousCount > 0 else { return nil }

        let busiestTitle = previousBusiest.map { WeekdayView.dayFormatter.weekdaySymbols[$0 - 1] }
        let busiestPart = busiestTitle.map { "busiest \($0)" } ?? "no limits"

        return "last week · \(countText(for: previousCount)) · \(busiestPart) · \(changeText)"
    }

    private var changeText: String {
        let difference = limitCount - previousCount
        if difference > 0 { return "\(difference) more" }
        if difference < 0 { return "\(-difference) fewer" }
        return "the same"
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: 12) {
                        weekdayPanel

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
        .sheet(item: $selectedWeekday) { selection in
            WeekdayDetailView(weekday: selection.id, events: events)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            (
                Text(">").foregroundStyle(Theme.green)
                + Text(" weekday").foregroundStyle(Theme.text)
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

    private var weekdayPanel: some View {
        panel("LIMITS BY WEEKDAY") {
            if hasHistory {
                chart

                if let busiestText {
                    Text(busiestText)
                        .font(.mono(12))
                        .foregroundStyle(Theme.muted)
                        .padding(.top, 12)
                }

                if let quietestText {
                    Text(quietestText)
                        .font(.mono(11))
                        .foregroundStyle(Theme.muted)
                        .padding(.top, 4)
                }
            } else {
                Text("no history yet")
                    .font(.mono(13))
                    .foregroundStyle(Theme.muted)
                    .padding(.vertical, 6)
            }

            if !isFourWeeks, let previousText {
                Text(previousText)
                    .font(.mono(11))
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 6)
            }

            windowPicker
                .padding(.top, 10)

            periodPicker
                .padding(.top, 8)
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

    /// The stretch the bars cover, opened at seven days.
    private var periodPicker: some View {
        HStack(spacing: 6) {
            choice("7 days", isSelected: !isFourWeeks) {
                isFourWeeks = false
            }

            choice("4 weeks", isSelected: isFourWeeks) {
                isFourWeeks = true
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
                ForEach(slots) { slot in
                    Button {
                        selectedWeekday = WeekdaySelection(id: slot.id)
                    } label: {
                        VStack(spacing: 6) {
                            Text("\(slot.count)")
                                .font(.mono(12))
                                .foregroundStyle(Theme.text.opacity(0.85))

                            RoundedRectangle(cornerRadius: 3)
                                .fill(barColor(for: slot))
                                .frame(width: 26)
                                .frame(height: barHeight(for: slot))
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(height: Self.chartHeight + 22, alignment: .bottom)
            .background(alignment: .bottom) {
                Rectangle()
                    .fill(Theme.hairline)
                    .frame(height: 1)
            }

            HStack(spacing: 10) {
                ForEach(slots) { slot in
                    HStack(spacing: 4) {
                        Circle()
                            .fill(slot.id == todayWeekday ? Theme.green : Color.clear)
                            .frame(width: 4, height: 4)

                        Text(slot.initial)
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
                factRow("limits", value: "\(limitCount)")
                separator
                factRow("days", value: "\(periodDays)")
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

            Text(isFourWeeks ? "from the stored log · last twenty-eight days" : "from the stored log · last seven days")
                .font(.mono(11))
                .foregroundStyle(Theme.muted)

            Spacer(minLength: 0)
        }
        .padding(.leading, 4)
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

    private func countText(for count: Int) -> String {
        count == 1 ? "1 limit" : "\(count) limits"
    }

    private var updatedText: String {
        guard let lastUpdated else { return "no update yet" }
        return lastUpdated.formatted(date: .omitted, time: .standard)
    }

    /// The calendar's current weekday, so today's initial is the one marked.
    private var todayWeekday: Int {
        Calendar.current.component(.weekday, from: Date())
    }

    /// A busy weekday reads green, a middling one amber, a quiet one muted.
    private func barColor(for slot: WeekdaySlot) -> Color {
        guard let busiest, busiest.count > 0, slot.count > 0 else {
            return Color(hex: 0x3A3A3A)
        }

        let share = Double(slot.count) / Double(busiest.count)
        if share >= 0.75 { return Theme.green }
        if share >= 0.5 { return Theme.amber }
        return Theme.muted
    }

    private func barHeight(for slot: WeekdaySlot) -> CGFloat {
        guard let busiest, busiest.count > 0, slot.count > 0 else { return 3 }

        let share = Double(slot.count) / Double(busiest.count)
        return max(6, Self.chartHeight * share)
    }

    // MARK: - Copy

    /// The weekdays and totals as the clipboard and the share sheet see them.
    private var summaryText: String {
        var lines = slots.map { slot in
            "\(slot.title) · \(countText(for: slot.count))"
        }

        if let busiestText {
            lines.append(busiestText)
        }

        lines.append("limits: \(limitCount)")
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
