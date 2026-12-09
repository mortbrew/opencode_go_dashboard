//
//  WindowsView.swift
//  OpenCode Go
//
//  Each window's share of the stored limits, then every limit newest first.
//

import SwiftUI
import UIKit

struct WindowsView: View {
    let events: [RateLimitEvent]
    /// The dashboard's window order, which the bars follow.
    let order: [UsagePeriod]

    @Environment(\.dismiss) private var dismiss
    @State private var isCopied = false

    private static let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private var periods: [UsagePeriod] {
        order.isEmpty ? UsagePeriod.allCases : order
    }

    /// The stored limits, newest first.
    private var entries: [RateLimitEvent] {
        events.sorted { $0.occurredAt > $1.occurredAt }
    }

    private func count(for period: UsagePeriod) -> Int {
        entries.filter { $0.period == period }.count
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: 12) {
                        sharesPanel
                        limitsPanel

                        note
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
                + Text(" windows").foregroundStyle(Theme.text)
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

    private var sharesPanel: some View {
        panel("BY WINDOW") {
            VStack(spacing: 0) {
                ForEach(Array(periods.enumerated()), id: \.element) { index, period in
                    if index > 0 {
                        separator
                    }

                    shareRow(for: period)
                }

                if !entries.isEmpty {
                    separator

                    Text(sharesText)
                        .font(.mono(11))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 10)
                        .padding(.leading, 2)
                }
            }
        }
    }

    private func shareRow(for period: UsagePeriod) -> some View {
        let count = count(for: period)
        let share = entries.isEmpty ? 0 : Double(count) / Double(entries.count)

        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                Text(period.shortTitle)
                    .font(.mono(13))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)

                Text("\(count) of \(entries.count)")
                    .font(.mono(12))
                    .foregroundStyle(Theme.muted)
            }

            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Theme.hairline)
                    .frame(height: 4)

                GeometryReader { proxy in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Theme.green.opacity(0.7))
                        .frame(width: max(share > 0 ? 3 : 0, proxy.size.width * share))
                }
                .frame(height: 4)
            }
        }
        .padding(.vertical, 10)
    }

    private var limitsPanel: some View {
        panel("ALL LIMITS") {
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
                }
            }
        }
    }

    private func row(for event: RateLimitEvent) -> some View {
        HStack(spacing: 12) {
            Text(event.period.shortTitle)
                .font(.mono(13))
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(WindowsView.clock.string(from: event.occurredAt))
                .font(.mono(15, .semibold))
                .foregroundStyle(Theme.text)

            Text("\(event.percent)%")
                .font(.mono(15, .semibold))
                .foregroundStyle(percentTint(for: event.percent))
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.vertical, 10)
    }

    // MARK: - Notes

    private var note: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(Theme.green)
                .frame(width: 6, height: 6)

            Text("the bars come from the stored log")
                .font(.mono(11))
                .foregroundStyle(Theme.muted)

            Spacer(minLength: 0)
        }
        .padding(.leading, 4)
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

    /// The stored total and each window's share of it, as one muted line.
    private var sharesText: String {
        let total = entries.count
        let shares = periods.map { period in
            let share = Double(count(for: period)) / Double(max(total, 1)) * 100
            return "\(period.shortTitle) \(Int(share.rounded()))%"
        }

        return (["\(total) limits"] + shares).joined(separator: " · ")
    }

    /// A full limit reads green, a partial one amber, anything quieter plain.
    private func percentTint(for percent: Int) -> Color {
        if percent >= 100 { return Theme.green }
        if percent >= 50 { return Theme.amber }
        return Theme.text
    }
}
