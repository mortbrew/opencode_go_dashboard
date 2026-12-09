//
//  RecentErrorsSection.swift
//  OpenCode Go
//
//  A collapsed panel with the last failed refreshes.
//

import SwiftUI
import UIKit

struct RecentErrorsSection: View {
    let failures: [RefreshFailure]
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
            HStack(spacing: 8) {
                Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .frame(width: 10, alignment: .center)

                Text("recent errors")
                    .font(.mono(12, .semibold))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var expandedContent: some View {
        if failures.isEmpty {
            Text("no errors yet")
                .font(.mono(11))
                .foregroundStyle(Theme.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
        } else {
            VStack(spacing: 0) {
                columnTitles

                ForEach(failures) { failure in
                    row(for: failure)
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
            Text("time")
                .frame(width: 88, alignment: .leading)
            Text("reason")
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.mono(9))
        .foregroundStyle(Theme.muted)
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 6)
    }

    private func row(for failure: RefreshFailure) -> some View {
        HStack(spacing: 8) {
            Text(failure.timeStamp)
                .foregroundStyle(Theme.muted)
                .frame(width: 88, alignment: .leading)
            Text(failure.reason)
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .lineLimit(1)
        }
        .font(.mono(11))
        .padding(.horizontal, 14)
        .padding(.vertical, 5)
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

    /// Puts the table on the clipboard, one line per failed refresh.
    private func copyLog() {
        let lines = failures.map { failure in
            "\(failure.timeStamp) · \(failure.reason)"
        }
        UIPasteboard.general.string = lines.joined(separator: "\n")
        isCopied = true

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            isCopied = false
        }
    }
}
