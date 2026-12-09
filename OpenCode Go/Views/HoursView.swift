//
//  HoursView.swift
//  OpenCode Go
//
//  The last 24 hours of rate-limited time, hour by hour.
//

import SwiftUI
import UIKit

struct HoursView: View {
    let events: [RateLimitEvent]
    let lastUpdated: Date?

    @Environment(\.dismiss) private var dismiss
    @State private var isCopied = false
    /// True for two seconds after the chosen window's numbers were copied.
    @State private var isWindowCopied = false
    /// The window whose limited minutes the chart shows; nil is every window.
    @State private var focus: UsagePeriod?

    private static let chartHeight: CGFloat = 104

    private static let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: 12) {
                        chartPanel
                        totalsPanel

                        windowCopyRow

                        noteRow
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
                + Text(" hours").foregroundStyle(Theme.text)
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
        panel("LIMITED BY HOUR") {
            if isIdle {
                Text("no limits in 24h")
                    .font(.mono(13))
                    .foregroundStyle(Theme.muted)
                    .padding(.vertical, 6)
            } else {
                chart

                Text(busiestText)
                    .font(.mono(12))
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 8)
            }

            windowPicker
                .padding(.top, 10)
        }
    }

    private var windowPicker: some View {
        HStack(spacing: 6) {
            choice("all windows", period: nil)

            ForEach(UsagePeriod.allCases) { period in
                choice(period.shortTitle, period: period)
            }

            Spacer(minLength: 0)
        }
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

    private var chart: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(slots) { slot in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(barColor(for: slot))
                        .frame(maxWidth: .infinity)
                        .frame(height: barHeight(for: slot))
                }
            }
            .frame(height: Self.chartHeight, alignment: .bottom)
            .background(alignment: .bottom) {
                Rectangle()
                    .fill(Theme.hairline)
                    .frame(height: 1)
            }

            axisLabels
        }
    }

    private var axisLabels: some View {
        HStack(spacing: 0) {
            Text(Self.clock.string(from: slots[0].start))

            Spacer(minLength: 0)

            Text(Self.clock.string(from: slots[8].start))

            Spacer(minLength: 0)

            Text(Self.clock.string(from: slots[16].start))

            Spacer(minLength: 0)

            Text("now")
        }
        .font(.mono(11))
        .foregroundStyle(Theme.muted)
    }

    private var totalsPanel: some View {
        panel("TOTALS") {
            VStack(spacing: 0) {
                factRow("limited today", value: limitedText)
                separator
                factRow("limits", value: "\(limitCount)")
                separator
                factRow("last update", value: updatedText)
            }
        }
    }

    /// The chosen window's own numbers to copy and share, while it has limits.
    @ViewBuilder
    private var windowCopyRow: some View {
        if let text = windowSummaryText {
            HStack(spacing: 10) {
                Button(action: copyWindowSummary) {
                    HStack(spacing: 6) {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 11, weight: .semibold))

                        Text(isWindowCopied ? "copied" : "copy")
                            .font(.mono(11, .semibold))
                    }
                    .foregroundStyle(Theme.muted)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                ShareLink(item: text) {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 11, weight: .semibold))

                        Text("share")
                            .font(.mono(11, .semibold))
                    }
                    .foregroundStyle(Theme.muted)
                    .contentShape(Rectangle())
                }
            }
            .padding(.leading, 4)
        }
    }

    private var noteRow: some View {
        HStack(spacing: 8) {
            Text("the bars come from the stored rate-limit log")
                .font(.mono(11))
                .foregroundStyle(Theme.muted)

            Spacer(minLength: 8)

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
        }
        .padding(.horizontal, 4)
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
                .font(.mono(14))
                .foregroundStyle(Theme.text)

            Spacer(minLength: 8)

            Text(value)
                .font(.mono(14))
                .foregroundStyle(Theme.text)
        }
        .padding(.vertical, 9)
    }

    private var separator: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(height: 1)
    }

    // MARK: - Values

    /// One hour of the last day, oldest first, so the newest sits at the right.
    private struct HourSlot: Identifiable {
        let id: Int
        let start: Date
        let seconds: TimeInterval
    }

    /// The entries the chosen window contributes, or every entry for all windows.
    private var focusedEvents: [RateLimitEvent] {
        guard let focus else { return events }
        return events.filter { $0.period == focus }
    }

    private var slots: [HourSlot] {
        let now = Date()
        let calendar = Calendar.current
        let currentHour = calendar.dateInterval(of: .hour, for: now)?.start ?? now
        let windowStart = now.addingTimeInterval(-86_400)

        return (0..<24).map { index in
            let start = currentHour.addingTimeInterval(TimeInterval(index - 23) * 3_600)
            let end = start.addingTimeInterval(3_600)
            var seconds: TimeInterval = 0

            for event in focusedEvents {
                let from = max(max(event.occurredAt, windowStart), start)
                let to = min(event.endedAt ?? now, min(end, now))
                seconds += max(to.timeIntervalSince(from), 0)
            }

            return HourSlot(id: index, start: start, seconds: seconds)
        }
    }

    private var totalSeconds: TimeInterval {
        slots.reduce(0) { $0 + $1.seconds }
    }

    private var isIdle: Bool {
        totalSeconds < 1
    }

    private var busiest: HourSlot? {
        slots.max { $0.seconds < $1.seconds }
    }

    private var limitCount: Int {
        let dayAgo = Date().addingTimeInterval(-86_400)
        return focusedEvents.filter { $0.occurredAt >= dayAgo }.count
    }

    private var limitedText: String {
        totalSeconds >= 1 ? RateLimitDuration.total(totalSeconds) : "none"
    }

    private var updatedText: String {
        guard let lastUpdated else { return "no update yet" }
        return lastUpdated.formatted(date: .omitted, time: .standard)
    }

    private var busiestText: String {
        guard let busiest, busiest.seconds >= 1 else { return "no limits in 24h" }
        let hour = Self.clock.string(from: busiest.start)
        return "busiest \(hour) · \(RateLimitDuration.total(busiest.seconds)) limited"
    }

    private func barColor(for slot: HourSlot) -> Color {
        guard let busiest, busiest.seconds > 0, slot.seconds >= 1 else {
            return Color(hex: 0x3A3A3A)
        }

        let share = slot.seconds / busiest.seconds
        if share >= 0.6 { return Theme.green }
        if share >= 0.25 { return Theme.amber }
        return Theme.muted
    }

    private func barHeight(for slot: HourSlot) -> CGFloat {
        guard let busiest, busiest.seconds > 0, slot.seconds >= 1 else { return 3 }

        let share = slot.seconds / busiest.seconds
        return max(6, Self.chartHeight * share)
    }

    // MARK: - Copy

    private var summaryText: String {
        var lines: [String] = []

        // A narrowed summary names the window it covers; all windows stay unnamed.
        if let focus {
            lines.append("window: \(focus.shortTitle)")
        }

        lines.append("limited today: \(limitedText)")
        lines.append("limits: \(limitCount)")
        lines.append(busiestText)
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

    /// The chosen window as the clipboard sees it, or nil for all windows and a
    /// window with no limits in the last day.
    private var windowSummaryText: String? {
        guard let focus, totalSeconds >= 1 else { return nil }

        let hour = busiest.map { Self.clock.string(from: $0.start) } ?? "—"
        let limits = limitCount == 1 ? "1 limit" : "\(limitCount) limits"
        return "\(focus.shortTitle) · \(RateLimitDuration.total(totalSeconds)) limited · \(limits) · busiest \(hour)"
    }

    private func copyWindowSummary() {
        guard let text = windowSummaryText else { return }

        UIPasteboard.general.string = text
        isWindowCopied = true

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            isWindowCopied = false
        }
    }
}
