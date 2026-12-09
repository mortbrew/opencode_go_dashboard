//
//  AboutView.swift
//  OpenCode Go
//
//  App version, the API it talks to, the active key and the allowance split.
//

import SwiftUI
import UIKit

struct AboutView: View {
    let model: UsageViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var isCopied = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: 12) {
                        appPanel
                        apiPanel
                        allowancePanel
                        note
                        allowanceNote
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
                + Text(" about").foregroundStyle(Theme.text)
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

    private var appPanel: some View {
        panel("APP") {
            HStack(spacing: 10) {
                Circle()
                    .fill(Theme.green)
                    .frame(width: 7, height: 7)

                Text("OpenCode Go")
                    .font(.mono(16, .semibold))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)
            }
            .padding(.vertical, 6)

            separator

            factRow("version", value: version)
            separator
            factRow("build", value: build)
        }
    }

    private var apiPanel: some View {
        panel("API") {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("endpoint")
                    .font(.mono(14))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 8)

                Text(endpointText)
                    .font(.mono(11))
                    .foregroundStyle(Theme.text)
                    .multilineTextAlignment(.trailing)
            }
            .padding(.vertical, 9)

            separator

            HStack(alignment: .center, spacing: 10) {
                Text("key")
                    .font(.mono(14))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 2) {
                    Text(model.activeAccount?.label ?? "no key")
                        .font(.mono(11))
                        .foregroundStyle(Theme.muted)

                    Text(model.maskedKey)
                        .font(.mono(11))
                        .foregroundStyle(Theme.text)
                }
            }
            .padding(.vertical, 9)
        }
    }

    private var allowancePanel: some View {
        panel("ALLOWANCE") {
            factRow("5-hour", value: "20%")
            separator
            factRow("weekly", value: "50%")
            separator
            factRow("monthly", value: "100%")

            Text("of the shared monthly allowance")
                .font(.mono(11))
                .foregroundStyle(Theme.muted)
                .padding(.top, 2)
        }
    }

    // MARK: - Notes

    private var note: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("numbers come from opencode.ai")
            Text("nothing is sent anywhere else")
        }
        .font(.mono(11))
        .foregroundStyle(Theme.muted)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 4)
        .padding(.top, 2)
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

    private var copyRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Button(action: copyDiagnostics) {
                    HStack(spacing: 8) {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 11, weight: .semibold))

                        Text("copy diagnostics")
                            .font(.mono(12, .semibold))

                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity)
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

                ShareLink(item: diagnosticsText) {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 11, weight: .semibold))

                        Text("share")
                            .font(.mono(12, .semibold))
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
            }

            if isCopied {
                Text("copied")
                    .font(.mono(11))
                    .foregroundStyle(Theme.muted)
                    .padding(.leading, 4)
            }
        }
        .padding(.top, 2)
    }

    /// The support snapshot: versions, endpoint, key, windows, settings, failures.
    private var diagnosticsText: String {
        var lines = [
            "OpenCode Go diagnostics",
            "version: \(version) (\(build))",
            "endpoint: \(endpointText)",
            "key: \(model.activeAccount?.label ?? "no key") · \(model.maskedKey)"
        ]

        if let usage = model.usage {
            for period in UsagePeriod.allCases {
                let limit = usage.usage[period]
                lines.append(
                    "\(period.title): \(limit.roundedPercent)% · \(limit.statusLabel) · \(limit.resetStamp(useUTC: AppSettings.shared.usesUTC))"
                )
            }
        } else {
            lines.append("usage: no reading yet")
        }

        let settings = AppSettings.shared
        lines.append(
            "settings: refresh \(settings.refreshInterval)s · amber \(settings.amberThreshold)% · red \(settings.redThreshold)% · \(settings.usesUTC ? "UTC" : "local") · logs \(settings.showLogs ? "on" : "off") · size \(settings.logSize)"
        )

        let failures = model.refreshFailures.prefix(5)
        if failures.isEmpty {
            lines.append("errors: none")
        } else {
            lines.append("errors: last \(failures.count)")
            for failure in failures {
                lines.append("\(failure.timeStamp) · \(failure.reason)")
            }
        }

        return lines.joined(separator: "\n")
    }

    private func copyDiagnostics() {
        UIPasteboard.general.string = diagnosticsText
        isCopied = true

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            isCopied = false
        }
    }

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
                .font(.mono(14))
                .foregroundStyle(Theme.text)

            Spacer(minLength: 8)

            Text(value)
                .font(.mono(14))
                .foregroundStyle(Theme.text)
        }
        .padding(.vertical, 9)
    }

    private var separator: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(height: 1)
    }

    // MARK: - Values

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    private var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    }

    private var endpointText: String {
        var text = UsageService.endpoint.absoluteString
        if let scheme = text.range(of: "https://") {
            text.removeSubrange(scheme)
        }
        return text
    }
}
