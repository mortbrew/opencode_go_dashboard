//
//  UsageRingView.swift
//  OpenCode Go
//
//  A ring gauge with the used percentage in its middle.
//

import SwiftUI

struct UsageRingView: View {
    let percent: Double
    let tint: Color
    let accessibilityText: String
    /// Projected usage at the reset time: the notch sits there. Nil while measuring.
    var projectedPercent: Double? = nil
    var size: CGFloat = 86
    var lineWidth: CGFloat = 6
    /// The window's high-water mark: a dim tick behind the current arc.
    var peakPercent: Int? = nil

    private var fraction: CGFloat {
        CGFloat(min(max(percent, 0), 100) / 100)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.07), lineWidth: lineWidth)

            if let peakPercent {
                Capsule()
                    .fill(Theme.muted.opacity(0.55))
                    .frame(width: 2, height: lineWidth)
                    .offset(y: -(size / 2 - lineWidth / 2))
                    .rotationEffect(.degrees(min(max(peakPercent, 0), 100) / 100 * 360))
            }

            Circle()
                .trim(from: 0, to: fraction)
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: tint.opacity(0.45), radius: 5)
                .animation(.easeInOut(duration: 0.6), value: fraction)

            if let projectedPercent {
                Capsule()
                    .fill(Theme.text.opacity(0.8))
                    .frame(width: max(2, size * 0.012), height: max(6, size * 0.045))
                    .offset(y: -(size / 2 - lineWidth - 4))
                    .rotationEffect(.degrees(min(max(projectedPercent, 0), 100) / 100 * 360))
                    .animation(.easeInOut(duration: 0.6), value: projectedPercent)
            }

            VStack(spacing: -size * 0.01) {
                Text("\(Int(min(max(percent, 0), 100).rounded()))")
                    .font(.mono(size * 0.28, .semibold))
                    .foregroundStyle(Theme.text)
                Text("%")
                    .font(.mono(size * 0.105))
                    .foregroundStyle(Theme.muted)
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }
}

struct StatusBadge: View {
    let label: String
    let tint: Color

    var body: some View {
        Text(label.uppercased())
            .font(.mono(9, .semibold))
            .tracking(0.6)
            .foregroundStyle(tint)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 4))
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .stroke(tint.opacity(0.35), lineWidth: 0.5)
            )
    }
}
