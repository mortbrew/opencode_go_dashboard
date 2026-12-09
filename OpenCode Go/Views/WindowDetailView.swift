//
//  WindowDetailView.swift
//  OpenCode Go
//
//  One limit window on its own: the big gauge, the facts, and that window's
//  rate limit history.
//

import SwiftUI
import UIKit

struct WindowDetailView: View {
    let period: UsagePeriod
    let limit: UsageLimit
    let peak: UsagePeak?
    let events: [RateLimitEvent]
    let lastUpdated: Date?

    @Environment(\.dismiss) private var dismiss
    @State private var isCopied = false
    @State private var isHistoryCopied = false

    private var tint: Color {
        UsageTint.color(percent: limit.clampedPercent, isRateLimited: limit.isRateLimited)
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                TimelineView(.periodic(from: .now, by: 1)) { context in
                    ScrollView {
                        VStack(spacing: 12) {
                            hero(now: context.date)
                            windowFacts(now: context.date)
                            limitedPanel
                            copyRow
                            allowanceNote
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 28)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            (
                Text(">").foregroundStyle(Theme.green)
                + Text(" \(period.title)").foregroundStyle(Theme.text)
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
        .padding(.bottom, 14)
    }

    // MARK: - Panels

    private func hero(now: Date) -> some View {
        let pace = UsagePace.make(period: period, limit: limit, now: now)

        return VStack(spacing: 12) {
            UsageRingView(
                percent: limit.clampedPercent,
                tint: tint,
                accessibilityText: "\(period.title), \(limit.roundedPercent) percent used, \(limit.statusLabel)",
                projectedPercent: pace.projectedPercent,
                size: 164,
                lineWidth: 7,
                peakPercent: peak?.percent
            )
            .padding(.top, 10)

            StatusBadge(label: limit.statusLabel, tint: limit.isRateLimited ? Theme.red : Theme.green)

            Text(limit.countdown(from: now))
                .font(.mono(15))
                .foregroundStyle(limit.isResetting(from: now) ? Theme.amber : Theme.text)

            Text(pace.text)
                .font(.mono(12))
                .foregroundStyle(pace.exhaustsBeforeReset ? Theme.amber : Theme.muted)

            Text(limit.resetStamp(useUTC: AppSettings.shared.usesUTC))
                .font(.mono(11))
                .foregroundStyle(Theme.muted)

            if let peak {
                Text("peak \(peak.percent)%")
                    .font(.mono(11))
                    .foregroundStyle(Theme.muted)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 14)
        .padding(.vertical, 18)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Theme.hairline, lineWidth: 1)
        )
    }

    private func windowFacts(now: Date) -> some View {
        panel("WINDOW") {
            VStack(spacing: 0) {
                factRow("allowance", value: period.detail)
                separator
                factRow("resets", value: limit.timeLeft(from: now))
                separator
                factRow("last update", value: lastUpdatedText)
            }
        }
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
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 9)
    }

    private var limitedPanel: some View {
        panel("LIMITED SINCE") {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Text("when")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("used")
                        .frame(width: 52, alignment: .trailing)
                }
                .font(.mono(10))
                .foregroundStyle(Theme.muted)

                separator
                    .padding(.top, 8)

                if events.isEmpty {
                    Text("no rate limits for this window")
                        .font(.mono(11))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 8)
                } else {
                    ForEach(events) { event in
                        HStack(spacing: 8) {
                            Text(event.timeStamp)
                                .foregroundStyle(Theme.text)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text("\(event.percent)%")
                                .foregroundStyle(Theme.red)
                                .frame(width: 52, alignment: .trailing)
                        }
                        .font(.mono(12))
                        .padding(.vertical, 7)
                    }

                    separator
                        .padding(.top, 4)

                    historyActions
                }
            }
        }
    }

    /// "copy" for this window's own entries, apart from the sheet's copy row.
    private var historyActions: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                Spacer(minLength: 0)

                Button(action: copyHistory) {
                    Text("copy")
                        .font(.mono(11))
                        .foregroundStyle(Theme.muted)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            if isHistoryCopied {
                Text("copied")
                    .font(.mono(11))
                    .foregroundStyle(Theme.muted)
            }
        }
        .padding(.top, 8)
    }

    /// Puts this window's entries on the clipboard, one line each.
    private func copyHistory() {
        let lines = events.map { event in
            let lasted = event.lastedText ?? (limit.isRateLimited ? "now" : "—")
            return "\(event.timeStamp) · \(lasted) · \(event.percent)%"
        }
        UIPasteboard.general.string = lines.joined(separator: "\n")
        isHistoryCopied = true

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            isHistoryCopied = false
        }
    }

    private var copyRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button(action: copySummary) {
                HStack(spacing: 8) {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 11, weight: .semibold))

                    Text("copy")
                        .font(.mono(12, .semibold))

                    Spacer(minLength: 0)
                }
                .foregroundStyle(Theme.muted)
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Theme.hairline, lineWidth: 1)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isCopied {
                Text("copied")
                    .font(.mono(11))
                    .foregroundStyle(Theme.muted)
                    .padding(.leading, 4)
            }
        }
    }

    /// Puts this window's summary on the clipboard as plain text.
    private func copySummary() {
        let now = Date()
        let pace = UsagePace.make(period: period, limit: limit, now: now)

        var lines = [
            "\(period.title): \(limit.roundedPercent)% · \(limit.statusLabel)",
            limit.countdown(from: now),
            pace.text
        ]
        if let peak {
            lines.append("peak \(peak.percent)%")
        }
        lines.append(limit.resetStamp(useUTC: AppSettings.shared.usesUTC))

        UIPasteboard.general.string = lines.joined(separator: "\n")
        isCopied = true

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            isCopied = false
        }
    }

    private var allowanceNote: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(Theme.green)
                .frame(width: 6, height: 6)

            Text("shared monthly allowance")
                .font(.mono(11))
                .foregroundStyle(Theme.muted)

            Spacer(minLength: 0)
        }
        .padding(.leading, 4)
    }

    // MARK: - Building blocks

    private func panel<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.mono(11, .medium))
                .tracking(0.8)
                .foregroundStyle(Theme.muted)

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

    private var lastUpdatedText: String {
        guard let lastUpdated else { return "—" }
        return lastUpdated.formatted(date: .omitted, time: .standard)
    }
}
