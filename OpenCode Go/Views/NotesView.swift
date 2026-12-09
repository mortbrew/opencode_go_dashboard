//
//  NotesView.swift
//  OpenCode Go
//
//  Every window's limits in one list, newest first.
//

import SwiftUI
import UIKit

struct NotesView: View {
    let events: [RateLimitEvent]
    /// Empties the stored log, once the clear action is confirmed.
    let onClear: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var isCopied = false
    @State private var isExported = false
    @State private var isClearing = false
    @State private var isShowingExport = false
    /// The comma-separated file the export action shares, once it is written.
    @State private var exportURL: URL?
    /// What the search field holds, narrowing the list as it is typed.
    @State private var query = ""

    private static let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    /// The stored entries, newest first.
    private var entries: [RateLimitEvent] {
        events.sorted { $0.occurredAt > $1.occurredAt }
    }

    /// The rows the search keeps, matching the window and the percent.
    private var shownEntries: [RateLimitEvent] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty else { return entries }

        return entries.filter { event in
            event.period.shortTitle.lowercased().contains(needle)
                || "\(event.percent)".contains(needle)
                || "\(event.percent)%".contains(needle)
        }
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: 12) {
                        quietLine

                        searchField

                        limitsPanel

                        note

                        actions
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 28)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .preferredColorScheme(.dark)
        .task { writeExport() }
        .onChange(of: entries.count) { _, _ in
            writeExport()
        }
        .sheet(isPresented: $isShowingExport) {
            if let exportURL {
                NotesShareSheet(items: [exportURL])
            }
        }
        .alert("clear the log?", isPresented: $isClearing) {
            Button("clear", role: .destructive) {
                onClear()
            }
            Button("cancel", role: .cancel) {}
        } message: {
            Text("This removes every stored limit from this iPhone.")
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            (
                Text(">").foregroundStyle(Theme.green)
                + Text(" notes").foregroundStyle(Theme.text)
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

    /// The search field, narrowing the list to what it matches.
    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.muted)

            TextField("search window or percent", text: $query)
                .font(.mono(13))
                .foregroundStyle(Theme.text)
                .tint(Theme.green)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)

            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.muted)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("clear the search")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Theme.hairline, lineWidth: 1)
        )
    }

    /// How long it has been since the newest stored limit, ticking while open.
    @ViewBuilder
    private var quietLine: some View {
        if let newest = entries.first {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Text("quiet for \(RateLimitDuration.total(context.date.timeIntervalSince(newest.occurredAt)))")
                    .font(.mono(11))
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 4)
            }
        }
    }

    private var limitsPanel: some View {
        panel("ALL LIMITS") {
            if entries.isEmpty {
                Text("no limits yet")
                    .font(.mono(13))
                    .foregroundStyle(Theme.muted)
                    .padding(.vertical, 6)
            } else if shownEntries.isEmpty {
                Text("no matches")
                    .font(.mono(13))
                    .foregroundStyle(Theme.muted)
                    .padding(.vertical, 6)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(shownEntries.enumerated()), id: \.element.id) { index, event in
                        if index > 0 {
                            separator
                        }

                        row(for: event)
                    }

                    separator

                    Text(countText)
                        .font(.mono(12))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 10)
                        .padding(.leading, 2)
                }
            }
        }
    }

    private func row(for event: RateLimitEvent) -> some View {
        HStack(spacing: 12) {
            Text(event.period.shortTitle)
                .font(.mono(15))
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(NotesView.clock.string(from: event.occurredAt))
                .font(.mono(15, .semibold))
                .foregroundStyle(Theme.text)

            Text("\(event.percent)%")
                .font(.mono(15, .semibold))
                .foregroundStyle(percentTint(for: event.percent))
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.vertical, 11)
    }

    // MARK: - Notes

    private var note: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(Theme.green)
                .frame(width: 6, height: 6)

            Text("from the stored log · every window")
                .font(.mono(11))
                .foregroundStyle(Theme.muted)

            Spacer(minLength: 0)
        }
        .padding(.leading, 4)
    }

    // MARK: - Actions

    private var actions: some View {
        HStack(spacing: 8) {
            Button(action: copyList) {
                actionLabel(
                    symbol: "doc.on.doc",
                    title: isCopied ? "copied" : "copy"
                )
            }
            .buttonStyle(.plain)

            ShareLink(item: summaryText) {
                actionLabel(symbol: "square.and.arrow.up", title: "share")
            }

            Button(action: exportList) {
                actionLabel(
                    symbol: "doc.text",
                    title: isExported ? "exported" : "export"
                )
            }
            .buttonStyle(.plain)
            .disabled(exportURL == nil)
            .opacity(exportURL == nil ? 0.4 : 1)

            Button {
                isClearing = true
            } label: {
                actionLabel(symbol: "trash", title: "clear")
            }
            .buttonStyle(.plain)
            .disabled(entries.isEmpty)
            .opacity(entries.isEmpty ? 0.4 : 1)
        }
        .padding(.top, 2)
    }

    private func actionLabel(symbol: String, title: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .regular))

            Text(title)
                .font(.mono(11, .semibold))
        }
        .foregroundStyle(Theme.text.opacity(0.85))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Theme.background, in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Theme.hairline, lineWidth: 1)
        )
        .contentShape(Rectangle())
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

    private var countText: String {
        shownEntries.count == 1 ? "1 limit · newest first" : "\(shownEntries.count) limits · newest first"
    }

    /// A full limit reads green, a partial one amber, anything quieter plain.
    private func percentTint(for percent: Int) -> Color {
        if percent >= 100 { return Theme.green }
        if percent >= 50 { return Theme.amber }
        return Theme.text
    }

    // MARK: - Copy

    /// The list as the clipboard and the share sheet see it.
    private var summaryText: String {
        entries.map { event in
            "\(event.period.shortTitle) · \(NotesView.clock.string(from: event.occurredAt)) · \(event.percent)%"
        }
        .joined(separator: "\n")
    }

    private func copyList() {
        UIPasteboard.general.string = summaryText
        isCopied = true

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            isCopied = false
        }
    }

    // MARK: - Export

    /// The list as a comma-separated file, one line per entry.
    private var exportCSV: String {
        var lines = ["window,time,percent"]

        lines.append(contentsOf: entries.map { event in
            "\(event.period.shortTitle),\(NotesView.clock.string(from: event.occurredAt)),\(event.percent)%"
        })

        return lines.joined(separator: "\n")
    }

    /// Writes the comma-separated file the export action hands over.
    private func writeExport() {
        guard !entries.isEmpty else {
            exportURL = nil
            return
        }

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("opencode-go-limits.csv")

        do {
            try exportCSV.write(to: url, atomically: true, encoding: .utf8)
            exportURL = url
        } catch {
            exportURL = nil
        }
    }

    private func exportList() {
        guard exportURL != nil else { return }

        isShowingExport = true
        isExported = true

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            isExported = false
        }
    }
}

/// Hands a file to the system share sheet.
struct NotesShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
