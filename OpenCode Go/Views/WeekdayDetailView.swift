//
//  WeekdayDetailView.swift
//  OpenCode Go
//
//  One weekday's limits of the last seven days, newest first.
//

import SwiftUI
import UIKit

struct WeekdayDetailView: View {
    /// Calendar's weekday number: 1 is Sunday, 7 is Saturday.
    let weekday: Int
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
        return formatter
    }()

    /// The weekday's name, as the sheet writes it.
    private var title: String {
        WeekdayDetailView.dayFormatter.weekdaySymbols[weekday - 1].lowercased()
    }

    /// That weekday's limits of the last seven days, newest first.
    private var entries: [RateLimitEvent] {
        let calendar = Calendar.current
        let weekAgo = Date().addingTimeInterval(-7 * 86_400)

        return events
            .filter { event in
                event.occurredAt >= weekAgo
                    && calendar.component(.weekday, from: event.occurredAt) == weekday
            }
            .sorted { $0.occurredAt > $1.occurredAt }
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
                Text("no limits yet")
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

                    if let peakText {
                        Text(peakText)
                            .font(.mono(11))
                            .foregroundStyle(Theme.muted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 4)
                            .padding(.leading, 2)
                    }

                    copyAllRow
                        .padding(.top, 8)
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

            Text(WeekdayDetailView.clock.string(from: event.occurredAt))
                .font(.mono(15, .semibold))
                .foregroundStyle(Theme.text)

            Text("\(event.percent)%")
                .font(.mono(15, .semibold))
                .foregroundStyle(percentTint(for: event.percent))
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.vertical, 11)
    }

    /// The list's copy action, offered under its rows while the day has limits.
    private var copyAllRow: some View {
        HStack(spacing: 8) {
            Button(action: copyList) {
                HStack(spacing: 6) {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 11, weight: .semibold))

                    Text(isCopied ? "copied" : "copy all")
                        .font(.mono(12, .semibold))

                    Spacer(minLength: 0)
                }
                .foregroundStyle(Theme.muted)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.leading, 2)
    }

    private var note: some View {
        panel("NOTE") {
            HStack(spacing: 7) {
                Circle()
                    .fill(Theme.green)
                    .frame(width: 6, height: 6)

                Text("from the stored log · last seven days")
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
                Button(action: copyList) {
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
        "\(countLine) · newest first"
    }

    private var countLine: String {
        entries.count == 1 ? "1 limit" : "\(entries.count) limits"
    }

    /// The highest limit of the rows above, keeping the newest when two tie.
    private var peak: RateLimitEvent? {
        var best: RateLimitEvent?

        for event in entries where event.percent > (best?.percent ?? -1) {
            best = event
        }

        return best
    }

    /// The day's highest percent and when it hit, if the day has any limits.
    private var peakText: String? {
        guard let peak else { return nil }
        return "peak \(peak.percent)% · \(WeekdayDetailView.clock.string(from: peak.occurredAt))"
    }

    /// A full limit reads green, a partial one amber, anything quieter plain.
    private func percentTint(for percent: Int) -> Color {
        if percent >= 100 { return Theme.green }
        if percent >= 50 { return Theme.amber }
        return Theme.text
    }

    // MARK: - Copy

    /// The day's limits as the clipboard and the share sheet see them.
    private var summaryText: String {
        var lines = ["\(title) · \(countLine)"]

        lines.append(contentsOf: entries.map { event in
            "\(event.period.shortTitle) · \(WeekdayDetailView.clock.string(from: event.occurredAt)) · \(event.percent)%"
        })

        return lines.joined(separator: "\n")
    }

    private func copyList() {
        UIPasteboard.general.string = summaryText
        isCopied = true

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            isCopied = false
        }
    }
}
