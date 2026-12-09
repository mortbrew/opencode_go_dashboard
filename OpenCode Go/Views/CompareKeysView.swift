//
//  CompareKeysView.swift
//  OpenCode Go
//
//  Every saved key side by side with its last numbers and when it was read.
//

import SwiftUI
import UIKit

struct CompareKeysView: View {
    let accounts: [APIKeyAccount]
    let activeID: UUID?
    /// When a key's cached numbers were last saved, read from its own cache.
    let lastRead: (UUID) -> Date?

    @Environment(\.dismiss) private var dismiss
    @State private var isCopied = false

    private static let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: 12) {
                        keysPanel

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
                + Text(" keys").foregroundStyle(Theme.text)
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

    private var keysPanel: some View {
        panel("SAVED KEYS") {
            if accounts.isEmpty {
                Text("no keys yet")
                    .font(.mono(13))
                    .foregroundStyle(Theme.muted)
                    .padding(.vertical, 6)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(accounts.enumerated()), id: \.element.id) { index, account in
                        if index > 0 {
                            separator
                        }

                        row(for: account)
                    }
                }
            }
        }
    }

    private func row(for account: APIKeyAccount) -> some View {
        let isActive = account.id == activeID

        return HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(account.label)
                    .font(.mono(15, .semibold))
                    .foregroundStyle(Theme.text)

                Text(readText(for: account))
                    .font(.mono(12))
                    .foregroundStyle(Theme.muted)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 2) {
                Text(percentText(for: account))
                    .font(.mono(15, .semibold))
                    .foregroundStyle(isActive ? Theme.green : Theme.text)

                if isActive {
                    Text("active")
                        .font(.mono(10))
                        .foregroundStyle(Theme.muted)
                }
            }
        }
        .padding(.vertical, 10)
    }

    // MARK: - Notes

    private var note: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(Theme.green)
                .frame(width: 6, height: 6)

            Text("the numbers are each key's own cached reading")
                .font(.mono(11))
                .foregroundStyle(Theme.muted)

            Spacer(minLength: 0)
        }
        .padding(.leading, 4)
    }

    // MARK: - Copy

    /// The copy action, offered whenever a key is saved.
    @ViewBuilder
    private var copyRow: some View {
        if !accounts.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Button(action: copyList) {
                    HStack(spacing: 6) {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 11, weight: .semibold))

                        Text(isCopied ? "copied" : "copy")
                            .font(.mono(11, .semibold))
                    }
                    .foregroundStyle(Theme.muted)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.leading, 4)
        }
    }

    private func copyList() {
        UIPasteboard.general.string = summaryText
        isCopied = true

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            isCopied = false
        }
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

    private func readText(for account: APIKeyAccount) -> String {
        guard let savedAt = lastRead(account.id) else { return "never read" }
        return "read \(CompareKeysView.clock.string(from: savedAt))"
    }

    private func percentText(for account: APIKeyAccount) -> String {
        guard let percent = account.lastPercent else { return "—" }
        return "\(percent)%"
    }

    /// The list as the clipboard sees it.
    private var summaryText: String {
        accounts.map { account in
            "\(account.label) · \(percentText(for: account)) · \(readText(for: account))"
        }
        .joined(separator: "\n")
    }
}
