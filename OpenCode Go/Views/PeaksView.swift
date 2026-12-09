//
//  PeaksView.swift
//  OpenCode Go
//
//  How each window's high-water mark has risen, newest first.
//

import SwiftUI
import UIKit

struct PeaksView: View {
    let marks: [UsagePeriod: [UsagePeakMark]]
    /// The dashboard's window order, which these panels follow.
    let order: [UsagePeriod]

    @Environment(\.dismiss) private var dismiss
    @State private var isCopied = false

    private var periods: [UsagePeriod] {
        order.isEmpty ? UsagePeriod.allCases : order
    }

    /// Every mark, newest first, for the clipboard.
    private var allMarks: [(period: UsagePeriod, mark: UsagePeakMark)] {
        var all: [(period: UsagePeriod, mark: UsagePeakMark)] = []
        for period in periods {
            for mark in marks[period] ?? [] {
                all.append((period, mark))
            }
        }
        return all.sorted { $0.mark.reachedAt > $1.mark.reachedAt }
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: 12) {
                        ForEach(periods) { period in
                            panel(for: period)
                        }

                        note

                        copyRow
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
                + Text(" peaks").foregroundStyle(Theme.text)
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

    private func panel(for period: UsagePeriod) -> some View {
        let marksForPeriod = marks[period] ?? []

        return VStack(alignment: .leading, spacing: 0) {
            Text(period.title.uppercased())
                .font(.mono(11, .medium))
                .tracking(0.8)
                .foregroundStyle(Theme.muted)
                .padding(.bottom, 6)

            if marksForPeriod.isEmpty {
                Text("no peaks yet")
                    .font(.mono(14))
                    .foregroundStyle(Theme.muted)
                    .padding(.vertical, 9)
            } else {
                ForEach(Array(marksForPeriod.enumerated()), id: \.element.id) { index, mark in
                    if index > 0 {
                        Rectangle()
                            .fill(Theme.hairline)
                            .frame(height: 1)
                    }

                    row(for: mark, isLatest: index == 0)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Theme.hairline, lineWidth: 1)
        )
    }

    private func row(for mark: UsagePeakMark, isLatest: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(mark.percent)%")
                .font(.mono(20, .semibold))
                .foregroundStyle(
                    isLatest
                        ? UsageTint.color(percent: Double(mark.percent), isRateLimited: false)
                        : Theme.text
                )

            Text(mark.reachedText)
                .font(.mono(12))
                .foregroundStyle(Theme.muted)
        }
        .padding(.vertical, 9)
    }

    /// The copy action, only offered when a window has marks.
    @ViewBuilder
    private var copyRow: some View {
        if !allMarks.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Button(action: copyList) {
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
    }

    /// Puts every mark on the clipboard, newest first.
    private func copyList() {
        let lines = allMarks.map { entry in
            "\(entry.period.title) · \(entry.mark.percent)% · \(entry.mark.reachedText)"
        }
        UIPasteboard.general.string = lines.joined(separator: "\n")
        isCopied = true

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            isCopied = false
        }
    }

    private var note: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(Theme.green)
                .frame(width: 6, height: 6)

            Text("each mark belongs to the reset it was reached in")
                .font(.mono(11))
                .foregroundStyle(Theme.muted)

            Spacer(minLength: 0)
        }
        .padding(.leading, 4)
    }
}
