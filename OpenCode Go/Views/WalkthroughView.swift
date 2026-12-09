//
//  WalkthroughView.swift
//  OpenCode Go
//
//  The one-time welcome: what the rings show, the key, and what follows.
//

import SwiftUI

struct WalkthroughView: View {
    let onFinish: () -> Void

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: 14) {
                        hero
                        stepsPanel
                        gotItButton
                        readyNote
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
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
                + Text(" welcome").foregroundStyle(Theme.text)
            )
            .font(.mono(22, .semibold))

            Spacer(minLength: 8)

            Button(action: onFinish) {
                Text("skip")
                    .font(.mono(13, .semibold))
                    .foregroundStyle(Theme.muted)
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

    private var hero: some View {
        VStack(spacing: 12) {
            UsageRingView(
                percent: 42,
                tint: Theme.green,
                accessibilityText: "usage at a glance",
                projectedPercent: 44,
                size: 164,
                lineWidth: 7
            )
            .padding(.top, 12)

            Text("usage at a glance")
                .font(.mono(12))
                .foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Theme.hairline, lineWidth: 1)
        )
    }

    private var stepsPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("THREE STEPS")
                .font(.mono(11, .medium))
                .tracking(0.8)
                .foregroundStyle(Theme.muted)
                .padding(.bottom, 6)

            stepRow(
                number: "1.",
                title: "the gauges",
                detail: "5-hour, weekly and monthly limits with their resets"
            )

            separator

            stepRow(
                number: "2.",
                title: "the key",
                detail: "add a personal key from the settings gear"
            )

            separator

            stepRow(
                number: "3.",
                title: "the live detail",
                detail: "pace, peaks and a log of every rate limit"
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Theme.hairline, lineWidth: 1)
        )
    }

    private func stepRow(number: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number)
                .font(.mono(20, .semibold))
                .foregroundStyle(Theme.green)
                .frame(width: 26, alignment: .leading)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.mono(15, .semibold))
                    .foregroundStyle(Theme.text)

                Text(detail)
                    .font(.mono(12))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 9)
    }

    private var gotItButton: some View {
        Button(action: onFinish) {
            Text("got it")
                .font(.mono(15, .semibold))
                .foregroundStyle(Theme.background)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Theme.green, in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }

    private var readyNote: some View {
        Text("you can add a key whenever you're ready")
            .font(.mono(11))
            .foregroundStyle(Theme.muted)
            .frame(maxWidth: .infinity)
    }

    private var separator: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(height: 1)
    }
}
