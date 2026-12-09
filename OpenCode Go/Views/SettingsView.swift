//
//  SettingsView.swift
//  OpenCode Go
//
//  Refresh interval, colour thresholds, reset time zone and a key test.
//

import SwiftUI
import UIKit

struct SettingsView: View {
    let model: UsageViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var testText = ""
    @State private var testFailed = false
    @State private var isTesting = false
    @State private var isCopied = false
    @State private var isShowingAbout = false
    @State private var isShowingKeys = false
    @State private var isConfirmingReset = false
    @State private var isRenaming = false
    @State private var renameText = ""

    private var settings: AppSettings { AppSettings.shared }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: 12) {
                        refreshPanel
                        thresholdsPanel
                        resetPanel
                        logsPanel
                        keyPanel
                        manageRow
                        copyRow
                        savedNote
                        aboutRow
                        resetRow
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 28)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $isShowingAbout) {
            AboutView(model: model)
        }
        .sheet(isPresented: $isShowingKeys) {
            KeyManagerView(model: model)
        }
        .alert("rename key", isPresented: $isRenaming) {
            TextField("label (personal, teams)", text: $renameText)
            Button("save") {
                Task { await model.renameActiveAccount(label: renameText) }
            }
            Button("cancel", role: .cancel) {}
        } message: {
            Text("The active key's short label, used in the key menu and the about sheet.")
        }
        .alert("reset settings?", isPresented: $isConfirmingReset) {
            Button("reset", role: .destructive) {
                AppSettings.shared.resetToDefaults()
            }
            Button("cancel", role: .cancel) {}
        } message: {
            Text("Restores the refresh interval, colour thresholds, reset times, log panels and log size. Saved keys, their numbers and the logs themselves are kept.")
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            (
                Text(">").foregroundStyle(Theme.green)
                + Text(" settings").foregroundStyle(Theme.text)
            )
            .font(.mono(22, .semibold))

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

    private func panel<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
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

    private var refreshPanel: some View {
        panel("REFRESH") {
            HStack(spacing: 0) {
                ForEach(AppSettings.refreshChoices, id: \.self) { seconds in
                    segment(seconds)
                }
            }
            .padding(4)
            .background(Theme.background, in: RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Theme.hairline, lineWidth: 1)
            )

            Text("usage is fetched every \(settings.refreshInterval) seconds while this screen is open")
                .font(.mono(11))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)

            Text(fetchDurationText)
                .font(.mono(11))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)

            Button(action: refreshNow) {
                Text("refresh now")
                    .font(.mono(13, .semibold))
                    .foregroundStyle(Theme.green)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(Theme.green.opacity(0.05), in: RoundedRectangle(cornerRadius: 9))
                    .overlay(
                        RoundedRectangle(cornerRadius: 9)
                            .stroke(Theme.green.opacity(0.55), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
        }
    }

    /// Fetches at once: a fresh poll unless paused, where it is one fetch only.
    private func refreshNow() {
        Task {
            if model.isPaused {
                await model.refresh()
            } else {
                await model.activate()
            }
        }
    }

    /// "last fetch took 240ms", "fetching…" or "no fetch yet".
    private var fetchDurationText: String {
        if model.isRefreshing {
            return "fetching…"
        }
        guard let duration = model.lastFetchDuration else {
            return "no fetch yet"
        }
        if duration < 1 {
            return "last fetch took \(max(1, Int((duration * 1000).rounded())))ms"
        }
        return "last fetch took \(String(format: "%.1f", duration))s"
    }

    private func segment(_ seconds: Int) -> some View {
        let isSelected = settings.refreshInterval == seconds

        return Button {
            settings.setRefreshInterval(seconds)
        } label: {
            Text("\(seconds)s")
                .font(.mono(13, .semibold))
                .foregroundStyle(isSelected ? Theme.background : Theme.text)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background {
                    if isSelected {
                        RoundedRectangle(cornerRadius: 8).fill(Theme.green)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var thresholdsPanel: some View {
        panel("COLOUR THRESHOLDS") {
            thresholdRow(
                title: "amber from",
                value: settings.amberThreshold,
                tint: Theme.amber,
                canLower: settings.canLowerAmber,
                canRaise: settings.canRaiseAmber,
                lower: { settings.stepAmber(by: -5) },
                raise: { settings.stepAmber(by: 5) }
            )

            Rectangle()
                .fill(Theme.hairline)
                .frame(height: 1)

            thresholdRow(
                title: "red from",
                value: settings.redThreshold,
                tint: Theme.red,
                canLower: settings.canLowerRed,
                canRaise: settings.canRaiseRed,
                lower: { settings.stepRed(by: -5) },
                raise: { settings.stepRed(by: 5) }
            )

            Text("rate-limited windows are always red")
                .font(.mono(11))
                .foregroundStyle(Theme.muted)
        }
    }

    private func thresholdRow(
        title: String,
        value: Int,
        tint: Color,
        canLower: Bool,
        canRaise: Bool,
        lower: @escaping () -> Void,
        raise: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.mono(14))
                .foregroundStyle(Theme.text)

            Spacer(minLength: 8)

            Text("\(value)%")
                .font(.mono(15, .semibold))
                .foregroundStyle(tint)

            HStack(spacing: 0) {
                Button(action: lower) {
                    Image(systemName: "minus")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(width: 38, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!canLower)
                .opacity(canLower ? 1 : 0.3)

                Rectangle()
                    .fill(Theme.hairline)
                    .frame(width: 1, height: 20)

                Button(action: raise) {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(width: 38, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!canRaise)
                .opacity(canRaise ? 1 : 0.3)
            }
            .foregroundStyle(Theme.text)
            .background(Theme.background, in: RoundedRectangle(cornerRadius: 9))
            .overlay(
                RoundedRectangle(cornerRadius: 9)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
        }
    }

    private var resetPanel: some View {
        panel("RESET TIMES") {
            HStack(spacing: 10) {
                Text("show reset times in UTC")
                    .font(.mono(14))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 8)

                Toggle("", isOn: Binding(
                    get: { settings.usesUTC },
                    set: { settings.setUsesUTC($0) }
                ))
                .labelsHidden()
                .tint(Theme.green)
            }

            Text("weekly resets are Monday 00:00 UTC")
                .font(.mono(11))
                .foregroundStyle(Theme.muted)
        }
    }

    private var logsPanel: some View {
        panel("LOGS") {
            HStack(spacing: 10) {
                Text("show logs")
                    .font(.mono(14))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 8)

                Toggle("", isOn: Binding(
                    get: { settings.showLogs },
                    set: { settings.setShowLogs($0) }
                ))
                .labelsHidden()
                .tint(Theme.green)
            }

            Rectangle()
                .fill(Theme.hairline)
                .frame(height: 1)

            HStack(spacing: 10) {
                Text("log size")
                    .font(.mono(14))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 8)

                Text("\(settings.logSize) entries")
                    .font(.mono(13))
                    .foregroundStyle(Theme.text)

                HStack(spacing: 0) {
                    Button {
                        stepLogSize(by: -1)
                    } label: {
                        Image(systemName: "minus")
                            .font(.system(size: 13, weight: .semibold))
                            .frame(width: 38, height: 34)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!canLowerLogSize)
                    .opacity(canLowerLogSize ? 1 : 0.3)

                    Rectangle()
                        .fill(Theme.hairline)
                        .frame(width: 1, height: 20)

                    Button {
                        stepLogSize(by: 1)
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 13, weight: .semibold))
                            .frame(width: 38, height: 34)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!canRaiseLogSize)
                    .opacity(canRaiseLogSize ? 1 : 0.3)
                }
                .foregroundStyle(Theme.text)
                .background(Theme.background, in: RoundedRectangle(cornerRadius: 9))
                .overlay(
                    RoundedRectangle(cornerRadius: 9)
                        .stroke(Theme.hairline, lineWidth: 1)
                )
            }

            Text("recent limits and errors on the dashboard")
                .font(.mono(11))
                .foregroundStyle(Theme.muted)
        }
    }

    private var canLowerLogSize: Bool {
        guard let index = AppSettings.logSizeChoices.firstIndex(of: settings.logSize) else { return false }
        return index > 0
    }

    private var canRaiseLogSize: Bool {
        guard let index = AppSettings.logSizeChoices.firstIndex(of: settings.logSize) else { return false }
        return index < AppSettings.logSizeChoices.count - 1
    }

    private func stepLogSize(by delta: Int) {
        let choices = AppSettings.logSizeChoices
        guard let index = choices.firstIndex(of: settings.logSize) else { return }

        let next = min(max(index + delta, 0), choices.count - 1)
        guard choices[next] != settings.logSize else { return }

        settings.setLogSize(choices[next])
        Task { await model.applyLogSize() }
    }

    private var keyPanel: some View {
        panel("KEY") {
            VStack(alignment: .leading, spacing: 2) {
                Text(model.maskedKey)
                    .font(.mono(14))
                    .foregroundStyle(Theme.text)

                HStack(spacing: 6) {
                    Text(model.activeAccount?.label ?? "no key")
                        .font(.mono(11))
                        .foregroundStyle(Theme.muted)

                    if model.activeAccount != nil {
                        Button {
                            renameText = model.activeAccount?.label ?? ""
                            isRenaming = true
                        } label: {
                            Image(systemName: "pencil")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Theme.muted)
                                .frame(width: 22, height: 22)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Button(action: runTest) {
                HStack(spacing: 8) {
                    if isTesting {
                        ProgressView()
                            .controlSize(.mini)
                            .tint(Theme.green)
                    }

                    Text("test key")
                        .font(.mono(13, .semibold))
                }
                .foregroundStyle(Theme.green)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Theme.green.opacity(0.05), in: RoundedRectangle(cornerRadius: 9))
                .overlay(
                    RoundedRectangle(cornerRadius: 9)
                        .stroke(Theme.green.opacity(0.55), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .disabled(isTesting)

            if !testText.isEmpty {
                Text(testText)
                    .font(.mono(11))
                    .foregroundStyle(testFailed ? Theme.red : Theme.green)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var manageRow: some View {
        Button {
            isShowingKeys = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "key.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.green)

                Text("manage keys")
                    .font(.mono(12, .semibold))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var copyRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Button(action: copySummary) {
                    HStack(spacing: 8) {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 12, weight: .semibold))

                        Text("copy summary")
                            .font(.mono(13, .semibold))

                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(Theme.text)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Theme.hairline, lineWidth: 1)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                ShareLink(item: model.usageSummary) {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 12, weight: .semibold))

                        Text("share")
                            .font(.mono(12, .semibold))
                    }
                    .foregroundStyle(Theme.muted)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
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
    }

    private var aboutRow: some View {
        Button {
            isShowingAbout = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "book")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.green)

                Text("about")
                    .font(.mono(12, .semibold))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var resetRow: some View {
        Button {
            isConfirmingReset = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.red)

                Text("reset settings")
                    .font(.mono(12, .semibold))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var savedNote: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(Theme.green)
                .frame(width: 6, height: 6)

            Text("saved automatically")
                .font(.mono(11))
                .foregroundStyle(Theme.muted)

            Spacer(minLength: 0)
        }
        .padding(.top, 2)
        .padding(.leading, 4)
    }

    // MARK: - Actions

    private func runTest() {
        guard !isTesting else { return }
        isTesting = true

        Task { @MainActor in
            let result = await model.testActiveKey()
            testText = result.text
            testFailed = result.isError
            isTesting = false
        }
    }

    private func copySummary() {
        UIPasteboard.general.string = model.usageSummary
        isCopied = true

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            isCopied = false
        }
    }
}