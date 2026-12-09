//
//  KeyManagerView.swift
//  OpenCode Go
//
//  Every saved key in one list, with its state, percent, rename and use.
//

import SwiftUI
import UIKit

struct KeyManagerView: View {
    let model: UsageViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var renameTarget: UUID?
    @State private var isRenaming = false
    @State private var renameText = ""
    @State private var isShowingAddKey = false
    /// The row whose masked value was just put on the clipboard.
    @State private var copiedID: UUID?
    /// True for two seconds after the whole list was copied.
    @State private var isCopied = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: 12) {
                        if !model.accounts.isEmpty {
                            keysPanel
                        }

                        if model.accounts.count < UsageViewModel.accountLimit {
                            addRow
                        }

                        if !model.accounts.isEmpty {
                            copyRow
                        }

                        note
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 28)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .preferredColorScheme(.dark)
        .alert("rename key", isPresented: $isRenaming) {
            TextField("label (personal, teams)", text: $renameText)
            Button("save") {
                if let target = renameTarget {
                    Task { await model.renameAccount(target, label: renameText) }
                }
                renameTarget = nil
            }
            Button("cancel", role: .cancel) {
                renameTarget = nil
            }
        } message: {
            Text("The key's short label, used in the key menu and the about sheet.")
        }
        .sheet(isPresented: $isShowingAddKey) {
            AddKeyView(model: model)
        }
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
        VStack(alignment: .leading, spacing: 0) {
            Text("SAVED KEYS")
                .font(.mono(11, .medium))
                .tracking(0.8)
                .foregroundStyle(Theme.muted)
                .padding(.horizontal, 14)
                .padding(.top, 14)
                .padding(.bottom, 4)

            ForEach(Array(model.accounts.enumerated()), id: \.element.id) { index, account in
                if index > 0 {
                    Rectangle()
                        .fill(Theme.hairline)
                        .frame(height: 1)
                        .padding(.leading, 14)
                }

                row(for: account)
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

    private func row(for account: APIKeyAccount) -> some View {
        let isActive = account.id == model.activeAccountID

        return HStack(spacing: 0) {
            Rectangle()
                .fill(isActive ? Theme.green : Color.clear)
                .frame(width: 3)

            HStack(spacing: 10) {
                ZStack {
                    if isActive {
                        Circle()
                            .fill(Theme.green)
                            .frame(width: 7, height: 7)
                    }
                }
                .frame(width: 10)

                VStack(alignment: .leading, spacing: 4) {
                    Text(account.label)
                        .font(.mono(15, .semibold))
                        .foregroundStyle(Theme.text)

                    Text(maskedLine(for: account))
                        .font(.mono(11))
                        .foregroundStyle(Theme.muted)

                    if let savedAt = model.lastReading(for: account.id) {
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            Text("updated \(RelativeAge.text(from: savedAt, to: context.date))")
                                .font(.mono(10))
                                .foregroundStyle(Theme.muted)
                        }
                    }
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 2) {
                    Text(percentText(for: account))
                        .font(.mono(14, .semibold))
                        .foregroundStyle(isActive ? Theme.green : Theme.text)

                    HStack(spacing: 2) {
                        if isKeyStored(for: account) {
                            Button {
                                copy(account)
                            } label: {
                                Group {
                                    if copiedID == account.id {
                                        Text("copied")
                                            .font(.mono(10))
                                    } else {
                                        Image(systemName: "doc.on.doc")
                                            .font(.system(size: 11, weight: .semibold))
                                    }
                                }
                                .foregroundStyle(Theme.muted)
                                .frame(height: 22)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }

                        Button {
                            renameTarget = account.id
                            renameText = account.label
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

                Button {
                    Task { await model.selectAccount(account.id) }
                } label: {
                    Text("use")
                        .font(.mono(12, .semibold))
                        .foregroundStyle(Theme.muted)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color(hex: 0x1E1E1E), in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
    }

    private var addRow: some View {
        Button {
            isShowingAddKey = true
        } label: {
            Text("add key…")
                .font(.mono(14, .semibold))
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Theme.background, in: RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Theme.green.opacity(0.6), lineWidth: 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }

    /// The copy action, offered while at least one key is saved.
    private var copyRow: some View {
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

    private var note: some View {
        Text("up to five keys, stored in the keychain")
            .font(.mono(11))
            .foregroundStyle(Theme.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 4)
    }

    // MARK: - Values

    private func maskedLine(for account: APIKeyAccount) -> String {
        guard let stored = ApiKeyManager.shared.get(key: account.keyName),
              !stored.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return "no reading yet"
        }
        return APIKeyAccount.mask(stored)
    }

    /// True when the row's key is still in the keychain, so it has a value to copy.
    private func isKeyStored(for account: APIKeyAccount) -> Bool {
        guard let stored = ApiKeyManager.shared.get(key: account.keyName) else { return false }
        return !stored.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Puts one key's label and masked value on the clipboard, like "personal · oc_sk_••••3f9a".
    private func copy(_ account: APIKeyAccount) {
        guard let stored = ApiKeyManager.shared.get(key: account.keyName) else { return }
        let key = stored.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return }

        UIPasteboard.general.string = "\(account.label) · \(APIKeyAccount.mask(key))"
        copiedID = account.id

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            if copiedID == account.id {
                copiedID = nil
            }
        }
    }

    /// Puts every saved key on the clipboard, one line per key.
    private func copyList() {
        let lines = model.accounts.map { account -> String in
            guard let stored = ApiKeyManager.shared.get(key: account.keyName) else {
                return "\(account.label) · no reading yet"
            }
            let key = stored.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty else { return "\(account.label) · no reading yet" }
            return "\(account.label) · \(APIKeyAccount.mask(key))"
        }
        guard !lines.isEmpty else { return }

        UIPasteboard.general.string = lines.joined(separator: "\n")
        isCopied = true

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            isCopied = false
        }
    }

    private func percentText(for account: APIKeyAccount) -> String {
        guard let percent = account.lastPercent else { return "—" }
        return "\(percent)%"
    }
}
