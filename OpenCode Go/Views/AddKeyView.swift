//
//  AddKeyView.swift
//  OpenCode Go
//
//  The first key: a label, the key itself, and a check before it is saved.
//

import SwiftUI

struct AddKeyView: View {
    let model: UsageViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var label = ""
    @State private var key = ""
    @State private var errorText: String?
    @State private var isAdding = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        keyPanel

                        if let errorText {
                            Text(errorText)
                                .font(.mono(13))
                                .foregroundStyle(Theme.red)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.leading, 4)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 2)
                }
                .scrollBounceBehavior(.basedOnSize)

                addButton
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            (
                Text(">").foregroundStyle(Theme.green)
                + Text(" add key").foregroundStyle(Theme.text)
            )
            .font(.mono(20, .semibold))

            Spacer(minLength: 8)

            Button {
                dismiss()
            } label: {
                Text("cancel")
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

    // MARK: - Panel

    private var keyPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("YOUR KEY")
                .font(.mono(11, .medium))
                .tracking(0.8)
                .foregroundStyle(Theme.muted)
                .padding(.bottom, 8)

            VStack(alignment: .leading, spacing: 12) {
                field(title: "label", placeholder: "personal", text: $label, weight: .semibold)

                separator

                field(title: "key", placeholder: "oc_sk_…", text: $key, weight: .regular)

                separator

                VStack(alignment: .leading, spacing: 2) {
                    Text("create a personal key at console.opencode.ai")
                    Text("under Account > Personal API keys")
                }
                .font(.mono(12))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
        }
    }

    private func field(
        title: String,
        placeholder: String,
        text: Binding<String>,
        weight: Font.Weight
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.mono(13))
                .foregroundStyle(Theme.muted)

            TextField(placeholder, text: text)
                .textFieldStyle(.plain)
                .font(.mono(17, weight))
                .foregroundStyle(Theme.text)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
        }
    }

    private var separator: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(height: 1)
    }

    // MARK: - Add

    private var addButton: some View {
        VStack(spacing: 10) {
            Button(action: addKey) {
                HStack(spacing: 8) {
                    if isAdding {
                        ProgressView()
                            .controlSize(.mini)
                            .tint(Theme.background)
                    }

                    Text("add key")
                        .font(.mono(16, .semibold))
                }
                .foregroundStyle(Theme.background)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Theme.green, in: RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
            .disabled(isAdding)

            Text("stored in the keychain on this iPhone")
                .font(.mono(12))
                .foregroundStyle(Theme.muted)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 16)
    }

    private func addKey() {
        guard !isAdding else { return }

        let trimmedKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else {
            errorText = "enter a key first"
            return
        }

        isAdding = true

        Task { @MainActor in
            let failure = await model.checkKey(trimmedKey)
            isAdding = false

            if let failure {
                errorText = Self.message(for: failure)
                return
            }

            guard model.addAccount(label: label, value: trimmedKey) else {
                errorText = "could not store the key, try again"
                return
            }

            errorText = nil
            dismiss()
        }
    }

    private static func message(for error: UsageError) -> String {
        switch error {
        case .unauthorized:
            return "the key was rejected, check it and try again"
        case .notEntitled:
            return "this key's workspace has no Go subscription"
        case .offline:
            return "offline, check your connection and try again"
        default:
            return error.testDescription
        }
    }
}
