//
//  HourLimitsView.swift
//  OpenCode Go
//
//  The limits of one hour of the last day.
//

import SwiftUI
import UIKit

struct HourLimitsView: View {
    /// The moment the hour began.
    let hour: Date
    let events: [RateLimitEvent]

    @Environment(\.dismiss) private var dismiss
    @State private var isCopied = false

    private static let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    /// The start of that hour.
    private var hourStart: Date {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month, .day, .hour], from: hour)
        return calendar.date(from: components) ?? hour
    }

    /// The hour as the header writes it, "20:00".
    private var title: String {
        HourLimitsView.clock.string(from: hourStart)
    }

    /// That hour's own limits, newest first.
    private var entries: [RateLimitEvent] {
        guard let end = Calendar.current.date(byAdding: .hour, value: 1, to: hourStart) else { return [] }

        return events
            .filter { $0.occurredAt >= hourStart && $0.occurredAt < end }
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
        panel("LIMITS · \(title)") {
            if entries.isEmpty {
                Text("no limits that hour")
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

            Text(HourLimitsView.clock.string(from: event.occurredAt))
                .font(.mono(15))
                .foregroundStyle(Theme.muted)

            Text("\(event.percent)%")
                .font(.mono(15, .semibold))
                .foregroundStyle(
                    UsageTint.color(percent: Double(event.percent), isRateLimited: false)
                )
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

                Text("from the stored log · last day")
                    .font(.mono(11))
                    .foregroundStyle(Theme.muted)

                Spacer(minLength: 0)
            }
        }
    }

    // MARK: - Actions

    /// The copy and share actions, offered while that hour has limits.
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
        entries.count == 1 ? "1 limit that hour" : "\(entries.count) limits that hour"
    }

    // MARK: - Copy

    /// That hour's limits as the clipboard and the share sheet see them.
    private var summaryText: String {
        var lines = entries.map { event in
            "\(event.period.shortTitle) · \(HourLimitsView.clock.string(from: event.occurredAt)) · \(event.percent)%"
        }

        lines.append(countText)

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
