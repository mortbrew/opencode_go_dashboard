//
//  RecentLimitsSection.swift
//  OpenCode Go
//
//  A collapsed panel under the gauges with the last rate limits the app saw.
//

import SwiftUI
import UIKit

struct RecentLimitsSection: View {
    let events: [RateLimitEvent]
    /// Windows that are rate-limited right now, so an open entry reads "now".
    let limitedPeriods: Set<UsagePeriod>
    let onClear: () -> Void

    @State private var isExpanded = false
    @State private var isCopied = false

    var body: some View {
        VStack(spacing: 0) {
            header

            if isExpanded {
                Rectangle()
                    .fill(Theme.hairline)
                    .frame(height: 1)

                expandedContent
            }
        }
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Theme.hairline, lineWidth: 1)
        )
    }

    private var header: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                isExpanded.toggle()
            }
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .frame(width: 10, alignment: .center)

                    Text("recent limits")
                        .font(.mono(12, .semibold))
                        .foregroundStyle(Theme.text)

                    Spacer(minLength: 0)
                }

                Text(limitedTodayText)
                    .font(.mono(10))
                    .foregroundStyle(Theme.muted)
                    .padding(.leading, 18)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// The window-time spent rate-limited in the last 24 hours, and how many
    /// separate limits were logged in it.
    private var limitedTodayText: String {
        let now = Date()
        let dayAgo = now.addingTimeInterval(-86_400)
        var seconds: TimeInterval = 0
        var count = 0

        for event in events where event.occurredAt >= dayAgo {
            count += 1

            let start = max(event.occurredAt, dayAgo)
            let end = min(event.endedAt ?? now, now)
            seconds += max(end.timeIntervalSince(start), 0)
        }

        guard count > 0 else { return "no limits in 24h" }

        let limits = count == 1 ? "1 limit" : "\(count) limits"
        return "\(RateLimitDuration.total(seconds)) today · \(limits)"
    }

    @ViewBuilder
    private var expandedContent: some View {
        if events.isEmpty {
            Text("no rate limits yet")
                .font(.mono(11))
                .foregroundStyle(Theme.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
        } else {
            VStack(spacing: 0) {
                columnTitles

                ForEach(events) { event in
                    row(for: event)
                }

                Rectangle()
                    .fill(Theme.hairline)
                    .frame(height: 1)

                actions
            }
        }
    }

    private var columnTitles: some View {
        HStack(spacing: 8) {
            Text("window")
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("time")
                .frame(width: 88, alignment: .trailing)
            Text("lasted")
                .frame(width: 52, alignment: .trailing)
            Text("used")
                .frame(width: 38, alignment: .trailing)
        }
        .font(.mono(9))
        .foregroundStyle(Theme.muted)
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 6)
    }

    private func row(for event: RateLimitEvent) -> some View {
        HStack(spacing: 8) {
            Text(event.period.shortTitle)
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(event.timeStamp)
                .foregroundStyle(Theme.muted)
                .frame(width: 88, alignment: .trailing)
            Text(lastedText(for: event))
                .foregroundStyle(Theme.muted)
                .frame(width: 52, alignment: .trailing)
            Text("\(event.percent)%")
                .foregroundStyle(Theme.red)
                .frame(width: 38, alignment: .trailing)
        }
        .font(.mono(11))
        .padding(.horizontal, 14)
        .padding(.vertical, 5)
    }

    /// "42m" for a limit that ended, "now" while it is still on.
    private func lastedText(for event: RateLimitEvent) -> String {
        if let lasted = event.lastedText {
            return lasted
        }
        if limitedPeriods.contains(event.period) {
            return "now"
        }
        return "—"
    }

    private var actions: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                Button(action: onClear) {
                    Text("clear")
                        .font(.mono(11))
                        .foregroundStyle(Theme.muted)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Spacer(minLength: 0)

                Button(action: copyLog) {
                    Text("copy")
                        .font(.mono(11))
                        .foregroundStyle(Theme.muted)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            if isCopied {
                Text("copied")
                    .font(.mono(11))
                    .foregroundStyle(Theme.muted)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    /// Puts the table on the clipboard as one line per entry.
    private func copyLog() {
        let lines = events.map { event in
            "\(event.period.shortTitle) · \(event.timeStamp) · \(lastedText(for: event)) · \(event.percent)%"
        }
        UIPasteboard.general.string = lines.joined(separator: "\n")
        isCopied = true

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            isCopied = false
        }
    }
}