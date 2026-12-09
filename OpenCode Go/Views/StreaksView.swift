//
//  StreaksView.swift
//  OpenCode Go
//
//  How long the windows have gone without hitting a limit.
//

import SwiftUI
import UIKit

struct StreaksView: View {
    let events: [RateLimitEvent]

    @Environment(\.dismiss) private var dismiss
    @State private var isCopied = false

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = "d MMM HH:mm"
        return formatter
    }()

    /// The stored limits, oldest first, so the gaps between them can be measured.
    private var entries: [RateLimitEvent] {
        events.sorted { $0.occurredAt < $1.occurredAt }
    }

    private var hasHistory: Bool {
        !entries.isEmpty
    }

    /// A quiet stretch between two limits.
    private struct Stretch {
        let start: Date
        let end: Date

        var seconds: TimeInterval {
            end.timeIntervalSince(start)
        }
    }

    /// The longest quiet stretch kept between two stored limits.
    private var longest: Stretch? {
        var best: Stretch?

        for (previous, next) in zip(entries, entries.dropFirst()) {
            let start = previous.endedAt ?? previous.occurredAt
            guard next.occurredAt > start else { continue }

            let stretch = Stretch(start: start, end: next.occurredAt)

            if let current = best {
                if stretch.seconds > current.seconds {
                    best = stretch
                }
            } else {
                best = stretch
            }
        }

        return best
    }

    /// One window's own quiet run, or nil when that window never limited.
    private func runText(for period: UsagePeriod, now: Date) -> String? {
        guard let newest = events
            .filter { $0.period == period }
            .map(\.occurredAt)
            .max() else {
            return nil
        }

        return RateLimitDuration.total(now.timeIntervalSince(newest))
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: 12) {
                        quietPanel

                        longestPanel

                        windowsPanel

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
                + Text(" streaks").foregroundStyle(Theme.text)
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

    private var quietPanel: some View {
        panel("QUIET NOW") {
            if hasHistory {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let quiet = quietValues(now: context.date)

                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text("\(quiet.days)")
                                .font(.mono(40, .semibold))
                                .foregroundStyle(Theme.green)

                            Text("days quiet")
                                .font(.mono(15))
                                .foregroundStyle(Theme.muted)

                            Spacer(minLength: 0)
                        }

                        Text(quiet.detail)
                            .font(.mono(12))
                            .foregroundStyle(Theme.muted)
                    }
                }
            } else {
                Text("no streaks yet")
                    .font(.mono(13))
                    .foregroundStyle(Theme.muted)
                    .padding(.vertical, 6)
            }
        }
    }

    private var longestPanel: some View {
        panel("LONGEST") {
            if let longest {
                factRow("stretch", value: RateLimitDuration.total(longest.seconds))

                Text("from \(StreaksView.dayFormatter.string(from: longest.start)) to \(StreaksView.dayFormatter.string(from: longest.end))")
                    .font(.mono(12))
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 6)
                    .padding(.leading, 2)
            } else {
                Text("no stretch yet")
                    .font(.mono(13))
                    .foregroundStyle(Theme.muted)
                    .padding(.vertical, 6)
            }
        }
    }

    private var windowsPanel: some View {
        panel("BY WINDOW") {
            VStack(spacing: 0) {
                ForEach(Array(UsagePeriod.allCases.enumerated()), id: \.element) { index, period in
                    if index > 0 {
                        separator
                    }

                    windowRow(for: period)
                }
            }
        }
    }

    private func windowRow(for period: UsagePeriod) -> some View {
        let run = runText(for: period, now: Date())

        return HStack(spacing: 10) {
            Text(period.shortTitle)
                .font(.mono(15))
                .foregroundStyle(Theme.text)

            Spacer(minLength: 8)

            Text(run ?? "never limited")
                .font(.mono(15, run == nil ? .regular : .semibold))
                .foregroundStyle(run == nil ? Theme.muted : Theme.text)
        }
        .padding(.vertical, 11)
    }

    // MARK: - Notes

    private var note: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(Theme.green)
                .frame(width: 6, height: 6)

            Text("from the stored log · all saved limits")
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

    /// The quiet run's whole days and its longer line, at one instant.
    private func quietValues(now: Date) -> (days: Int, detail: String) {
        guard let newest = entries.last else { return (0, "no limits yet") }

        let seconds = max(now.timeIntervalSince(newest.occurredAt), 0)
        let detail = "quiet for \(RateLimitDuration.total(seconds)) · since \(newest.timeStamp)"
        return (Int(seconds / 86_400), detail)
    }

    // MARK: - Copy

    /// The streaks as the clipboard and the share sheet see them.
    private var summaryText: String {
        var lines: [String] = []

        if hasHistory {
            lines.append(quietValues(now: Date()).detail)
        }

        if let longest {
            let total = RateLimitDuration.total(longest.seconds)
            let start = StreaksView.dayFormatter.string(from: longest.start)
            let end = StreaksView.dayFormatter.string(from: longest.end)
            lines.append("longest · \(total) · from \(start) to \(end)")
        }

        for period in UsagePeriod.allCases {
            lines.append("\(period.shortTitle) · \(runText(for: period, now: Date()) ?? "never limited")")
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
