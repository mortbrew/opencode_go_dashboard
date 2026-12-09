//
//  StatusScreenView.swift
//  OpenCode Go
//
//  The full screen shown for a blocking problem: no key, rejected key,
//  no subscription, or no network on first launch.
//

import SwiftUI

struct StatusScreenView: View {
    let presentation: ErrorPresentation
    /// Offers the first-key sheet while no key is saved.
    var showsAddKey: Bool = false
    let onAddKey: () -> Void
    let onRetry: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        Image(systemName: presentation.symbol)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.amber)
                            .frame(width: 30, height: 30)
                            .background(Theme.amber.opacity(0.10), in: RoundedRectangle(cornerRadius: 7))
                            .overlay(
                                RoundedRectangle(cornerRadius: 7)
                                    .stroke(Theme.amber.opacity(0.28), lineWidth: 1)
                            )

                        Text(presentation.title)
                            .font(.mono(17, .semibold))
                            .foregroundStyle(Theme.text)
                    }

                    Text(presentation.message)
                        .font(.mono(12))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)

                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(Array(presentation.steps.enumerated()), id: \.offset) { index, step in
                            HStack(alignment: .top, spacing: 8) {
                                Text("\(index + 1).")
                                    .font(.mono(11, .semibold))
                                    .foregroundStyle(Theme.green)
                                Text(step)
                                    .font(.mono(12))
                                    .foregroundStyle(Theme.text)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(.top, 2)
                }
                .padding(16)
                .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Theme.hairline, lineWidth: 1)
                )

                if showsAddKey {
                    Button(action: onAddKey) {
                        Text("add your first key")
                            .font(.mono(14, .semibold))
                            .foregroundStyle(Theme.background)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(Theme.green, in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                }

                Button(action: onRetry) {
                    HStack(spacing: 7) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 12, weight: .semibold))
                        Text("retry")
                            .font(.mono(13, .semibold))
                    }
                    .foregroundStyle(Theme.text)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Theme.panel, in: RoundedRectangle(cornerRadius: 10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(Theme.hairline, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)

                if let linkTitle = presentation.linkTitle, let url = presentation.linkURL {
                    Link(destination: url) {
                        HStack(spacing: 6) {
                            Text(linkTitle)
                                .font(.mono(12))
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundStyle(Theme.green)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 18)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}
