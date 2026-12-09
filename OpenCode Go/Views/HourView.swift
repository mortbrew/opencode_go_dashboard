//
//  HourView.swift
//  OpenCode Go
//
//  The last twenty-four hours of limits, hour by hour, newest first.
//

import SwiftUI
import UIKit

struct HourView: View {
    let events: [RateLimitEvent]

    @Environment(\.dismiss) private var dismiss
    @State private var isCopied = false
    /// The hour whose row was tapped, if any.
    @State private var selectedHour: HourChoice?

    /// An hour opened from its row.
    private struct HourChoice: Identifiable {
        /// The moment the hour began.
        let id: Date
    }

    private static let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    /// The stored limits of the last day, newest first.
    private var entries: [RateLimitEvent] {
        let dayAgo = Date().addingTimeInterval(-86_400)
        return events
            .filter { $0.occurredAt >= dayAgo }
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
        .sheet(item: $selectedHour) { choice in
            HourLimitsView(hour: choice.id, events: events)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            (
                Text(">").foregroundStyle(Theme.green)
                + Text(" hour").foregroundStyle(Theme.text)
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
        panel("EVERY LIMIT · BY HOUR") {
            if entries.isEmpty {
                Text("no limits in 24h")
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

                    separator

                    copyRow
                }
            }
        }
    }

    private func row(for event: RateLimitEvent) -> some View {
        Button {
            selectedHour = HourChoice(id: HourView.hourStart(of: event.occurredAt))
        } label: {
            HStack(spacing: 12) {
                Text(event.period.shortTitle)
                    .font(.mono(15))
                    .foregroundStyle(Theme.text)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(HourView.clock.string(from: event.occurredAt))
                    .font(.mono(15, .semibold))
                    .foregroundStyle(Theme.text)

                Text("\(event.percent)%")
                    .font(.mono(15, .semibold))
                    .foregroundStyle(percentTint(for: event.percent))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// The start of the hour that holds a moment.
    private static func hourStart(of date: Date) -> Date {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month, .day, .hour], from: date)
        return calendar.date(from: components) ?? date
    }

    // MARK: - Notes

    private var note: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(Theme.green)
                .frame(width: 6, height: 6)

            Text("from the stored log · last twenty-four hours")
                .font(.mono(11))
                .foregroundStyle(Theme.muted)

            Spacer(minLength: 0)
        }
        .padding(.leading, 4)
    }

    // MARK: - Actions

    /// The copy action, offered under the rows while the day has limits.
    private var copyRow: some View {
        HStack(spacing: 8) {
            Button(action: copyList) {
                HStack(spacing: 6) {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 11, weight: .semibold))

                    Text(isCopied ? "copied" : "copy")
                        .font(.mono(12, .semibold))

                    Spacer(minLength: 0)
                }
                .foregroundStyle(Theme.muted)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 10)
        .padding(.leading, 2)
    }

    /// The share action, offered while the day has limits.
    @ViewBuilder
    private var actions: some View {
        if !entries.isEmpty {
            ShareLink(item: summaryText) {
                actionLabel(symbol: "square.and.arrow.up", title: "share")
            }
            .padding(.top, 2)
        }
    }

    private func actionLabel(symbol: String, title: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .regular))

            Text(title)
                .font(.mono(13, .semibold))
        }
        .foregroundStyle(Theme.text.opacity(0.85))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .background(Theme.background, in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Theme.hairline, lineWidth: 1)
        )
        .contentShape(Rectangle())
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

    /// A full limit reads green, a partial one amber, anything quieter plain.
    private func percentTint(for percent: Int) -> Color {
        if percent >= 100 { return Theme.green }
        if percent >= 50 { return Theme.amber }
        return Theme.text
    }

    // MARK: - Copy

    /// The list as the clipboard and the share sheet see it.
    private var summaryText: String {
        entries.map { event in
            "\(event.period.shortTitle) · \(HourView.clock.string(from: event.occurredAt)) · \(event.percent)%"
        }
        .joined(separator: "\n")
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
