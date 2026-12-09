//
//  ResetsBoardView.swift
//  OpenCode Go
//
//  When each window resets next, soonest first.
//

import SwiftUI
import UIKit

struct ResetsBoardView: View {
    let windows: UsageWindows
    /// Each window's high-water mark, read from the same store as the dashboard.
    let peaks: [UsagePeriod: UsagePeak]
    /// The dashboard's saved window order, which the board follows.
    let order: [UsagePeriod]

    @Environment(\.dismiss) private var dismiss
    @State private var isCopied = false

    /// The three windows in the order the dashboard shows them.
    private var periods: [UsagePeriod] {
        order.isEmpty ? UsagePeriod.allCases : order
    }

    /// The window whose reset comes first, wherever it sits in the order.
    private var soonest: UsagePeriod? {
        periods.min { windows[$0].resetsAt < windows[$1].resetsAt }
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                TimelineView(.periodic(from: .now, by: 1)) { context in
                    ScrollView {
                        VStack(spacing: 12) {
                            board(now: context.date)
                            copyRow
                            stampNote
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
                + Text(" resets").foregroundStyle(Theme.text)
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

    // MARK: - Board

    private func board(now: Date) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("UPCOMING RESETS")
                .font(.mono(11, .medium))
                .tracking(0.8)
                .foregroundStyle(Theme.muted)
                .padding(.horizontal, 14)
                .padding(.top, 14)
                .padding(.bottom, 4)

            ForEach(Array(periods.enumerated()), id: \.element) { index, period in
                if index > 0 {
                    Rectangle()
                        .fill(Theme.hairline)
                        .frame(height: 1)
                        .padding(.leading, 14)
                }

                row(for: period, isNext: period == soonest, now: now)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Theme.hairline, lineWidth: 1)
        )
    }

    private func row(for period: UsagePeriod, isNext: Bool, now: Date) -> some View {
        let limit = windows[period]

        return HStack(spacing: 0) {
            Rectangle()
                .fill(isNext ? Theme.green : Color.clear)
                .frame(width: 3)

            HStack(spacing: 10) {
                Circle()
                    .fill(Theme.green)
                    .frame(width: 7, height: 7)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(period.title)
                            .font(.mono(14, .semibold))
                            .foregroundStyle(Theme.text)

                        if isNext {
                            nextTag
                        }
                    }

                    Text(limit.resetStamp(useUTC: AppSettings.shared.usesUTC))
                        .font(.mono(11))
                        .foregroundStyle(Theme.muted)

                    if let peak = peaks[period] {
                        Text("peak \(peak.percent)%")
                            .font(.mono(10))
                            .foregroundStyle(Theme.muted)
                    }
                }

                Spacer(minLength: 8)

                Text(limit.relativeCountdown(from: now))
                    .font(.mono(13))
                    .foregroundStyle(Theme.text)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
    }

    private var nextTag: some View {
        Text("next")
            .font(.mono(9, .semibold))
            .tracking(0.6)
            .foregroundStyle(Theme.green)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(Theme.green.opacity(0.12), in: RoundedRectangle(cornerRadius: 4))
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .stroke(Theme.green.opacity(0.45), lineWidth: 0.7)
            )
    }

    // MARK: - Notes

    private var copyRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button(action: copySchedule) {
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

    /// Puts the schedule on the clipboard as one line per window.
    private func copySchedule() {
        let now = Date()
        let lines = periods.map { period in
            let limit = windows[period]
            return "\(period.title) · \(limit.relativeCountdown(from: now)) · \(limit.resetStamp(useUTC: AppSettings.shared.usesUTC))"
        }
        UIPasteboard.general.string = lines.joined(separator: "\n")
        isCopied = true

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            isCopied = false
        }
    }

    private var stampNote: some View {
        Text("all times follow the reset stamps setting")
            .font(.mono(11))
            .foregroundStyle(Theme.muted)
            .padding(.leading, 4)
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
}
