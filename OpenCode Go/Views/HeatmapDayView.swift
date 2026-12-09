//
//  HeatmapDayView.swift
//  OpenCode Go
//
//  One day of the heatmap, and the limits it had, newest first.
//

import SwiftUI
import UIKit

struct HeatmapDayView: View {
    let day: Date
    let events: [RateLimitEvent]

    @Environment(\.dismiss) private var dismiss
    @State private var isCopied = false

    private static let clock: DateFormatter = {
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

    /// The day's name, as the sheet writes it.
    private var title: String {
        HeatmapDayView.dayFormatter.string(from: day).lowercased()
    }

    /// The limits that started on that day, newest first.
    private var entries: [RateLimitEvent] {
        let calendar = Calendar.current

        return events
            .filter { calendar.isDate($0.occurredAt, inSameDayAs: day) }
            .sorted { $0.occurredAt > $1.occurredAt }
    }

    /// How long the windows were limited that day.
    private var limitedSeconds: TimeInterval {
        let calendar = Calendar.current
        let now = Date()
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

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: 12) {
                        limitsPanel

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

    private var limitsPanel: some View {
        panel("LIMITS · \(title.uppercased())") {
            if entries.isEmpty {
                Text("no limits that day")
                    .font(.mono(13))
                    .foregroundStyle(Theme.muted)
                    .padding(.vertical, 6)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { index, event in
                        if index > 0 {
                            separator
                        }

                        row(for: event)
                    }

                    separator

                    Text(countText)
                        .font(.mono(12))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 10)
                        .padding(.leading, 2)

                    Text(limitedText)
                        .font(.mono(12))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 2)
                        .padding(.leading, 2)
                }
            }
        }
    }

    private func row(for event: RateLimitEvent) -> some View {
        HStack(spacing: 12) {
            Text(event.period.shortTitle)
                .font(.mono(15))
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(HeatmapDayView.clock.string(from: event.occurredAt))
                .font(.mono(15, .semibold))
                .foregroundStyle(Theme.text)

            Text("\(event.percent)%")
                .font(.mono(15, .semibold))
                .foregroundStyle(percentTint(for: event.percent))
                .frame(maxWidth: .infinity, alignment: .trailing)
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

                Text("from the stored log · last twenty-eight days")
                    .font(.mono(11))
                    .foregroundStyle(Theme.muted)

                Spacer(minLength: 0)
            }
        }
    }

    // MARK: - Actions

    /// The copy and share actions, offered while the day has limits.
    @ViewBuilder
    private var actions: some View {
        if !entries.isEmpty {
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
        entries.count == 1 ? "1 limit · newest first" : "\(entries.count) limits · newest first"
    }

    private var limitedText: String {
        guard limitedSeconds >= 1 else { return "no limits that day" }
        return "\(RateLimitDuration.total(limitedSeconds)) limited that day"
    }

    /// A full limit reads green, a partial one amber, anything quieter plain.
    private func percentTint(for percent: Int) -> Color {
        if percent >= 100 { return Theme.green }
        if percent >= 50 { return Theme.amber }
        return Theme.text
    }

    // MARK: - Copy

    /// The day as the clipboard and the share sheet see them.
    private var summaryText: String {
        var lines = ["\(title) · \(countText) · \(limitedText)"]

        lines.append(contentsOf: entries.map { event in
            "\(event.period.shortTitle) · \(HeatmapDayView.clock.string(from: event.occurredAt)) · \(event.percent)%"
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
